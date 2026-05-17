#!/bin/bash
# Quick update script to bring existing HyprDeb installations up to date
# Run this on the test machine to apply latest fixes without reinstalling

set -e

echo "=========================================="
echo "HyprDeb Quick Update"
echo "=========================================="
echo ""

# Colors
COLOR_GREEN='\033[0;32m'
COLOR_CYAN='\033[0;36m'
COLOR_RESET='\033[0m'

# Fix 1: Add user to netdev group (for iwd/impala access)
echo -e "${COLOR_CYAN}[1/2] Adding user to netdev group...${COLOR_RESET}"
if groups | grep -q '\bnetdev\b'; then
    echo "✓ User already in netdev group"
else
    sudo usermod -aG netdev $USER
    echo -e "${COLOR_GREEN}✓ Added to netdev group (logout/login required for effect)${COLOR_RESET}"
fi
echo ""

# Fix 2: Build and install wiremix
echo -e "${COLOR_CYAN}[2/2] Building and installing wiremix...${COLOR_RESET}"
if command -v wiremix &> /dev/null; then
    echo "✓ wiremix already installed"
else
    echo "Installing build dependencies..."
    sudo apt install -y --no-install-recommends \
        libpipewire-0.3-dev \
        pkg-config \
        clang

    echo "Building wiremix from source..."
    BUILD_DIR=$(mktemp -d)
    cd "$BUILD_DIR"

    git clone https://github.com/tsowell/wiremix.git
    cd wiremix
    cargo build --release

    echo "Installing wiremix..."
    sudo install -Dm755 target/release/wiremix /usr/local/bin/wiremix

    echo "Cleaning up..."
    cd ~
    rm -rf "$BUILD_DIR"

    echo -e "${COLOR_GREEN}✓ wiremix installed${COLOR_RESET}"
fi
echo ""

echo "=========================================="
echo "Update Complete!"
echo "=========================================="
echo ""
echo "Changes applied:"
echo "  • Added to netdev group (network management access)"
echo "  • Installed wiremix (audio control)"
echo ""
echo "⚠️  IMPORTANT: Log out and back in for netdev group to take effect"
echo ""
