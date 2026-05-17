#!/bin/bash
# Install packages from .deb files

echo "Creating temporary directory"
DEB_TMP_DIR="/tmp/hyprdeb-debs"
mkdir -p "$DEB_TMP_DIR"

echo "Installing Obsidian..."

OBSIDIAN_VERSION="1.10.6"
OBSIDIAN_DEB="obsidian_${OBSIDIAN_VERSION}_amd64.deb"
OBSIDIAN_URL="https://github.com/obsidianmd/obsidian-releases/releases/download/v${OBSIDIAN_VERSION}/${OBSIDIAN_DEB}"

if ! wget -O "$DEB_TMP_DIR/$OBSIDIAN_DEB" "$OBSIDIAN_URL"; then
    echo "ERROR: Failed to download Obsidian"
    exit 1
fi

if ! sudo apt install -y --no-install-recommends "$DEB_TMP_DIR/$OBSIDIAN_DEB"; then
    echo "ERROR: Failed to install Obsidian"
    exit 1
fi

echo "Obsidian installed successfully"

# Clean up temporary directory
echo "Cleaning up temporary files..."
rm -rf "$DEB_TMP_DIR"

echo "All .deb packages installed successfully"
