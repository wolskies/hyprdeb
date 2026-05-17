#!/bin/bash

# Tokyo Night inspired color scheme
COLOR_RESET='\033[0m'
COLOR_CYAN='\033[38;5;117m'      # Info messages
COLOR_GREEN='\033[38;5;158m'     # Success messages
COLOR_RED='\033[38;5;210m'       # Error messages
COLOR_YELLOW='\033[38;5;222m'    # Warning messages
COLOR_GRAY='\033[38;5;244m'      # Timestamps

# Initialize log file if HYPRDEB_INSTALL_LOG_FILE is set
if [[ -n "$HYPRDEB_INSTALL_LOG_FILE" ]]; then
    # Create log directory and file with proper permissions
    sudo mkdir -p "$(dirname "$HYPRDEB_INSTALL_LOG_FILE")" 2>/dev/null || true
    sudo touch "$HYPRDEB_INSTALL_LOG_FILE" 2>/dev/null || true
    sudo chown $USER:$USER "$HYPRDEB_INSTALL_LOG_FILE" 2>/dev/null || true

    # Add timestamp header to log
    echo "===========================================" >> "$HYPRDEB_INSTALL_LOG_FILE"
    echo "HyprDeb Installation Log - $(date)" >> "$HYPRDEB_INSTALL_LOG_FILE"
    echo "===========================================" >> "$HYPRDEB_INSTALL_LOG_FILE"
fi

# Log message to both console and file
log() {
    local message="$@"
    if [[ -n "$HYPRDEB_INSTALL_LOG_FILE" ]]; then
        echo "$message" | tee -a "$HYPRDEB_INSTALL_LOG_FILE"
    else
        echo "$message"
    fi
}

# Log error message to both console (stderr) and file
log_error() {
    local message="$@"
    local colored="${COLOR_RED}✗ $message${COLOR_RESET}"
    local plain="ERROR: $message"

    if [[ -n "$HYPRDEB_INSTALL_LOG_FILE" ]]; then
        echo "$plain" >> "$HYPRDEB_INSTALL_LOG_FILE"
        echo -e "$colored" >&2
    else
        echo -e "$colored" >&2
    fi
}

# Log success message to both console and file
log_success() {
    local message="$@"
    local colored="${COLOR_GREEN}✓ $message${COLOR_RESET}"
    local plain="✓ $message"

    if [[ -n "$HYPRDEB_INSTALL_LOG_FILE" ]]; then
        echo "$plain" >> "$HYPRDEB_INSTALL_LOG_FILE"
        echo -e "$colored"
    else
        echo -e "$colored"
    fi
}

# Log warning message to both console and file
log_warning() {
    local message="$@"
    local colored="${COLOR_YELLOW}⚠ $message${COLOR_RESET}"
    local plain="WARNING: $message"

    if [[ -n "$HYPRDEB_INSTALL_LOG_FILE" ]]; then
        echo "$plain" >> "$HYPRDEB_INSTALL_LOG_FILE"
        echo -e "$colored"
    else
        echo -e "$colored"
    fi
}

# Log info message with timestamp
log_info() {
    local message="$@"
    local timestamp="$(date '+%H:%M:%S')"
    local colored="${COLOR_GRAY}[$timestamp]${COLOR_RESET} ${COLOR_CYAN}→${COLOR_RESET} $message"
    local plain="[$timestamp] $message"

    if [[ -n "$HYPRDEB_INSTALL_LOG_FILE" ]]; then
        echo "$plain" >> "$HYPRDEB_INSTALL_LOG_FILE"
        echo -e "$colored"
    else
        echo -e "$colored"
    fi
}

# Print a visual separator
log_separator() {
    local char="${1:-━}"
    local width="${2:-50}"
    local line=$(printf "%${width}s" | tr ' ' "$char")
    echo -e "${COLOR_GRAY}$line${COLOR_RESET}"
}

# Print centered ASCII art
print_centered_logo() {
    local logo="$1"

    # Get terminal width, default to 80 if unavailable
    local term_width=$(tput cols 2>/dev/null || echo "80")

    # Calculate logo width (longest line, stripping ANSI codes for measurement)
    local logo_width=$(echo -e "$logo" | sed 's/\x1b\[[0-9;]*m//g' | awk '{ if (length > max) max = length } END { print max }')

    # Calculate left padding
    local padding=$(( (term_width - logo_width) / 2 ))

    # Ensure padding is not negative
    if [[ $padding -lt 0 ]]; then
        padding=0
    fi

    # Print logo with padding
    echo -e "$logo" | while IFS= read -r line; do
        printf "%${padding}s%s\n" "" "$line"
    done
}
