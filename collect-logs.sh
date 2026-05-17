#!/bin/bash
# Script to collect installer logs and optionally commit them to the repo

set -e

# Colors for output
COLOR_RESET='\033[0m'
COLOR_CYAN='\033[38;5;117m'
COLOR_GREEN='\033[38;5;158m'
COLOR_RED='\033[38;5;210m'
COLOR_YELLOW='\033[38;5;222m'

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOGS_DIR="$SCRIPT_DIR/test-logs"

# Log file location
LOG_FILE="/var/log/hyprdeb-install.log"

# Additional log files to collect
AUXILIARY_LOGS=(
    "/tmp/uwsm-build.log"
    "/tmp/mk-build-deps.log"
)

# Create logs directory if it doesn't exist
mkdir -p "$LOGS_DIR"

# Check if log file exists
if [[ ! -f "$LOG_FILE" ]]; then
    echo -e "${COLOR_RED}✗${COLOR_RESET} Log file not found: $LOG_FILE"
    echo -e "${COLOR_YELLOW}⚠${COLOR_RESET} Has the installer been run yet?"
    exit 1
fi

# Generate timestamped filename
TIMESTAMP=$(date +"%Y%m%d-%H%M%S")
HOSTNAME=$(hostname -s)
DEST_FILE="$LOGS_DIR/install-${HOSTNAME}-${TIMESTAMP}.log"

# Copy log file
echo -e "${COLOR_CYAN}→${COLOR_RESET} Collecting logs..."
if sudo test -f "$LOG_FILE"; then
    sudo cp "$LOG_FILE" "$DEST_FILE"
    sudo chown $USER:$USER "$DEST_FILE"
    echo -e "${COLOR_GREEN}✓${COLOR_RESET} Main log saved to: ${DEST_FILE}"
else
    echo -e "${COLOR_RED}✗${COLOR_RESET} Failed to access log file"
    exit 1
fi

# Append auxiliary logs if they exist
for aux_log in "${AUXILIARY_LOGS[@]}"; do
    if [[ -f "$aux_log" ]]; then
        echo -e "${COLOR_CYAN}→${COLOR_RESET} Found auxiliary log: $aux_log"
        {
            echo ""
            echo "==================== $(basename "$aux_log") ===================="
            echo ""
            cat "$aux_log"
        } >> "$DEST_FILE"
        echo -e "${COLOR_GREEN}✓${COLOR_RESET} Appended: $(basename "$aux_log")"
    fi
done

# Show log size and line count
LOG_SIZE=$(du -h "$DEST_FILE" | cut -f1)
LOG_LINES=$(wc -l < "$DEST_FILE")
echo -e "${COLOR_CYAN}→${COLOR_RESET} Log size: ${LOG_SIZE}, Lines: ${LOG_LINES}"

# Check if we're in a git repo and can push
CAN_PUSH=false
if git rev-parse --git-dir > /dev/null 2>&1; then
    # Check if we can access the remote (basic connectivity test)
    if git ls-remote --exit-code origin HEAD > /dev/null 2>&1; then
        CAN_PUSH=true
    fi
fi

echo ""
# Offer git commit/push if available
PUSHED_TO_GIT=false
if [[ "$CAN_PUSH" == "true" ]]; then
    read -p "Do you want to commit and push this log to GitLab? [y/N] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        cd "$SCRIPT_DIR"

        # Add the log file
        git add "$DEST_FILE"

        # Check if there are changes to commit
        if git diff --cached --quiet; then
            echo -e "${COLOR_YELLOW}⚠${COLOR_RESET} No changes to commit"
        else
            # Create commit
            COMMIT_MSG="Add test log: ${HOSTNAME} - ${TIMESTAMP}"
            git commit -m "$COMMIT_MSG"
            echo -e "${COLOR_GREEN}✓${COLOR_RESET} Committed: $COMMIT_MSG"

            # Push to remote
            echo -e "${COLOR_CYAN}→${COLOR_RESET} Pushing to GitLab..."
            if git push; then
                echo -e "${COLOR_GREEN}✓${COLOR_RESET} Log pushed to GitLab successfully"
                PUSHED_TO_GIT=true
            else
                echo -e "${COLOR_RED}✗${COLOR_RESET} Failed to push to GitLab"
                echo -e "${COLOR_YELLOW}⚠${COLOR_RESET} You can push manually later with: git push"
            fi
        fi
        echo ""
    fi
fi

# Always offer pastebin option (for sharing or backup)
if [[ "$PUSHED_TO_GIT" == "true" ]]; then
    read -p "Also upload to pastebin for easy sharing? [y/N] " -r
else
    read -p "Upload log to pastebin for easy sharing? [Y/n] " -r
fi

SHOULD_UPLOAD=false
if [[ "$PUSHED_TO_GIT" == "true" ]]; then
    # Default to no if already pushed to git
    if [[ $REPLY =~ ^[Yy] ]]; then
        SHOULD_UPLOAD=true
    fi
else
    # Default to yes if not pushed to git
    if [[ -z "$REPLY" || ! $REPLY =~ ^[Nn] ]]; then
        SHOULD_UPLOAD=true
    fi
fi

echo -e "${COLOR_CYAN}→${COLOR_RESET} Upload decision: SHOULD_UPLOAD=${SHOULD_UPLOAD} (REPLY='${REPLY}')"

if [[ "$SHOULD_UPLOAD" == "true" ]]; then
    echo -e "${COLOR_CYAN}→${COLOR_RESET} Uploading log to dpaste.com..."

    # Try dpaste.com API v2 (returns just the URL)
    DPASTE_RAW=$(cat "$DEST_FILE" | curl -s -F "content=<-" https://dpaste.com/api/v2/ 2>&1)

    # Clean up the response (remove any whitespace and extract URL)
    PASTE_URL=$(echo "$DPASTE_RAW" | tr -d '\r\n\t ' | grep -oE 'https://dpaste\.com/[A-Za-z0-9]+' | head -n1)

    if [[ -n "$PASTE_URL" && "$PASTE_URL" =~ ^https://dpaste\.com/ ]]; then
        # Add .txt for raw view
        PASTE_URL="${PASTE_URL}.txt"
        echo -e "${COLOR_GREEN}✓${COLOR_RESET} Log uploaded successfully!"
        echo ""
        echo -e "${COLOR_GREEN}Paste URL:${COLOR_RESET} ${PASTE_URL}"
        echo ""
        echo -e "${COLOR_CYAN}→${COLOR_RESET} Save this URL! The log will be available for 30 days."
        echo -e "${COLOR_CYAN}→${COLOR_RESET} To download on your dev machine:"
        echo -e "   wget ${PASTE_URL} -O ~/Projects/hyprdeb-install/test-logs/install-${HOSTNAME}-${TIMESTAMP}.log"
    else
        # Show what we received for debugging
        if [[ -n "$DPASTE_RAW" ]]; then
            echo -e "${COLOR_YELLOW}⚠${COLOR_RESET} dpaste.com returned unexpected response:"
            echo -e "${COLOR_YELLOW}Debug:${COLOR_RESET} ${DPASTE_RAW:0:200}"
        fi

        # Fallback to ix.io
        echo -e "${COLOR_YELLOW}⚠${COLOR_RESET} Trying ix.io instead..."
        PASTE_URL=$(curl -s -F "f:1=<${DEST_FILE}" ix.io 2>&1)

        # ix.io returns just the URL, clean it up
        PASTE_URL=$(echo "$PASTE_URL" | tr -d '\r\n' | grep -oE 'https?://[^ ]+' | head -n1)

        if [[ -n "$PASTE_URL" && "$PASTE_URL" =~ ^https?:// ]]; then
            echo -e "${COLOR_GREEN}✓${COLOR_RESET} Log uploaded successfully!"
            echo ""
            echo -e "${COLOR_GREEN}Paste URL:${COLOR_RESET} ${PASTE_URL}"
            echo ""
            echo -e "${COLOR_CYAN}→${COLOR_RESET} Save this URL! To download on your dev machine:"
            echo -e "   wget ${PASTE_URL} -O ~/Projects/hyprdeb-install/test-logs/install-${HOSTNAME}-${TIMESTAMP}.log"
        else
            echo -e "${COLOR_RED}✗${COLOR_RESET} Upload failed. Log is saved locally at:"
            echo -e "   ${DEST_FILE}"
            if [[ -n "$PASTE_URL" ]]; then
                echo -e "${COLOR_YELLOW}Debug:${COLOR_RESET} Received response: $PASTE_URL"
            fi
        fi
    fi
else
    echo -e "${COLOR_CYAN}→${COLOR_RESET} Log saved locally at: ${DEST_FILE}"
fi
