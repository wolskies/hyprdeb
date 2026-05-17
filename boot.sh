#!/bin/bash
set -eEo pipefail

# Tokyo Night inspired colors
COLOR_RESET='\033[0m'
COLOR_CYAN='\033[38;5;117m'
COLOR_GREEN='\033[38;5;158m'
COLOR_RED='\033[38;5;210m'
COLOR_YELLOW='\033[38;5;222m'
COLOR_GRAY='\033[38;5;244m'

# Verify sudo is available and working
if ! command -v sudo &> /dev/null; then
    echo -e "${COLOR_RED}✗ Error: sudo is not installed${COLOR_RESET}"
    echo ""
    echo "If you set a root password during Debian installation, you must"
    echo "manually install and configure sudo before running this installer:"
    echo ""
    echo -e "  ${COLOR_CYAN}su -${COLOR_RESET}"
    echo -e "  ${COLOR_CYAN}apt update && apt install -y sudo curl git${COLOR_RESET}"
    echo -e "  ${COLOR_CYAN}usermod -aG sudo $USER${COLOR_RESET}"
    echo -e "  ${COLOR_CYAN}exit${COLOR_RESET}"
    echo ""
    echo "Then re-run this installer."
    echo ""
    echo "OR reinstall Debian without setting a root password (leave it blank)"
    echo "and sudo will be configured automatically."
    exit 1
fi

if ! groups | grep -q '\bsudo\b'; then
    echo -e "${COLOR_RED}✗ Error: User '$USER' is not in the sudo group${COLOR_RESET}"
    echo ""
    echo "Please add yourself to the sudo group:"
    echo -e "  ${COLOR_CYAN}su -${COLOR_RESET}"
    echo -e "  ${COLOR_CYAN}usermod -aG sudo $USER${COLOR_RESET}"
    echo -e "  ${COLOR_CYAN}exit${COLOR_RESET}"
    echo ""
    echo "Then log out and back in, or run: ${COLOR_CYAN}newgrp sudo${COLOR_RESET}"
    exit 1
fi

# Verify sudo credentials
if ! sudo -v </dev/tty 2>/dev/null; then
    echo -e "${COLOR_RED}✗ Error: Unable to obtain sudo credentials${COLOR_RESET}"
    exit 1
fi

# Install curl and git if needed (Debian minimal install has wget but not curl)
PACKAGES_TO_INSTALL=()
if ! command -v curl &> /dev/null; then
    PACKAGES_TO_INSTALL+=(curl)
fi
if ! command -v git &> /dev/null; then
    PACKAGES_TO_INSTALL+=(git)
fi

if [ ${#PACKAGES_TO_INSTALL[@]} -gt 0 ]; then
    echo -e "${COLOR_CYAN}→${COLOR_RESET} Installing required packages: ${PACKAGES_TO_INSTALL[*]}..."
    sudo DEBIAN_FRONTEND=noninteractive apt update && sudo DEBIAN_FRONTEND=noninteractive apt install -y "${PACKAGES_TO_INSTALL[@]}"
    echo -e "${COLOR_GREEN}✓${COLOR_RESET} Packages installed"
fi

# Repository is fixed (since we're already fetching boot.sh from it)
HYPRDEB_REPO="https://gitlab.wolskinet.com/hyprdeb/hyprdeb-install.git"
# Branch can be customized via environment variable
HYPRDEB_REF="${HYPRDEB_REF:-main}"

echo ""
echo -e "${COLOR_CYAN}→${COLOR_RESET} Cloning HyprDeb..."
rm -rf ~/.local/share/hyprdeb/
git clone "$HYPRDEB_REPO" ~/.local/share/hyprdeb >/dev/null
echo -e "${COLOR_GREEN}✓${COLOR_RESET} HyprDeb cloned"

if [[ $HYPRDEB_REF != "main" ]]; then
  echo -e "${COLOR_CYAN}→${COLOR_RESET} Switching to branch: ${COLOR_GRAY}$HYPRDEB_REF${COLOR_RESET}"
  cd ~/.local/share/hyprdeb
  git fetch origin "${HYPRDEB_REF}" && git checkout "${HYPRDEB_REF}"
  cd -
  echo -e "${COLOR_GREEN}✓${COLOR_RESET} Branch switched"
fi

echo ""
echo -e "${COLOR_CYAN}→${COLOR_RESET} Cloning Omarchy..."
OMARCHY_REPO="${OMARCHY_REPO:-https://github.com/basecamp/omarchy.git}"
OMARCHY_REF="${OMARCHY_REF:-master}"
rm -rf ~/.local/share/omarchy/
git clone "$OMARCHY_REPO" ~/.local/share/omarchy >/dev/null
echo -e "${COLOR_GREEN}✓${COLOR_RESET} Omarchy cloned"

if [[ $OMARCHY_REF != "master" ]]; then
  echo -e "${COLOR_CYAN}→${COLOR_RESET} Switching to branch: ${COLOR_GRAY}$OMARCHY_REF${COLOR_RESET}"
  cd ~/.local/share/omarchy
  git fetch origin "${OMARCHY_REF}" && git checkout "${OMARCHY_REF}"
  cd -
  echo -e "${COLOR_GREEN}✓${COLOR_RESET} Branch switched"
fi

# Set up environment variables for patching
export HYPRDEB_PATH="$HOME/.local/share/hyprdeb"
export HYPRDEB_INSTALL="$HYPRDEB_PATH/install"
export OMARCHY_PATH="$HOME/.local/share/omarchy"
export OMARCHY_INSTALL="$OMARCHY_PATH/install"
export OMARCHY_INSTALL_LOG_FILE="/var/log/hyprdeb-install.log"
export HYPRDEB_INSTALL_LOG_FILE="/var/log/hyprdeb-install.log"

# Convert Debian to Sid before patching
echo ""
echo -e "${COLOR_CYAN}→${COLOR_RESET} Converting Debian to Sid repositories..."
source "$HYPRDEB_INSTALL/prepare/apt-sources.sh"
echo -e "${COLOR_GREEN}✓${COLOR_RESET} Sid conversion complete"

# Source logging utilities for patch script
source "$HYPRDEB_INSTALL/utils/logging.sh"

# Apply patches to Omarchy for Debian compatibility
echo ""
echo -e "${COLOR_CYAN}→${COLOR_RESET} Patching Omarchy for Debian..."
source "$HYPRDEB_INSTALL/prepare/patch-omarchy.sh"
echo -e "${COLOR_GREEN}✓${COLOR_RESET} Omarchy patched"

echo ""
echo -e "${COLOR_CYAN}Starting Omarchy installation...${COLOR_RESET}"
echo ""
source ~/.local/share/omarchy/install.sh
