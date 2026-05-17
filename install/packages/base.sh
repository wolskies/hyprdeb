#!/bin/bash
# HyprDeb base package installation for Debian
# This script runs under Omarchy's run_logged, so output goes to the install log

echo "Starting package installation..."

# Install essential prerequisites for HTTPS operations
echo "Installing prerequisites (curl, gpg, ca-certificates)..."
if ! sudo apt install -y --no-install-recommends curl gpg ca-certificates; then
    echo "ERROR: Failed to install prerequisites" >&2
    exit 1
fi

echo "Configuring third-party APT repositories"
source "$HYPRDEB_INSTALL/packages/base/apt-repos.sh"

echo "Installing base packages..."
if [[ -f "$HYPRDEB_INSTALL/hyprdeb-base.packages" ]]; then
    HYPRDEB_BASE_PACKAGES=($(grep -v '^#' "$HYPRDEB_INSTALL/hyprdeb-base.packages" | grep -v '^$'))
    if ! sudo apt install -y --no-install-recommends "${HYPRDEB_BASE_PACKAGES[@]}"; then
        echo "ERROR: Failed to install HYPRDEB base packages" >&2
        exit 1
    fi
else
    echo "ERROR: hyprdeb-base.packages file not found" >&2
    exit 1
fi

echo "Enabling waybar systemd service (systemd will manage waybar instead of Hyprland)..."
systemctl --user enable waybar.service 2>/dev/null || true
echo "waybar.service enabled"

echo "Building elephant and plugins from source"
source "$HYPRDEB_INSTALL/packages/base/elephant-build.sh"

echo "Installing Omarchy configuration packages"
source "$HYPRDEB_INSTALL/packages/base/omarchy-configs.sh"

echo "Installing Omarchy applications and utilities"
source "$HYPRDEB_INSTALL/packages/base/omarchy-apps.sh"

echo "Building and installing packages from source code"
source "$HYPRDEB_INSTALL/packages/base/install-from-source.sh"

echo "Installing packages from .deb files"
source "$HYPRDEB_INSTALL/packages/base/install-debs.sh"

echo "Installing uwsm"
source "$HYPRDEB_INSTALL/packages/base/uwsm.sh"

echo "Installing LazyDocker"
source "$HYPRDEB_INSTALL/packages/base/lazy-docker.sh"

echo "Installing additional fonts (JetBrainsMono Nerd Font, Cascadia Code, iA Writer)"
source "$HYPRDEB_INSTALL/packages/base/fonts.sh"

echo "Configuring walker autostart..."
# Create autostart directory and copy walker.desktop
# This ensures walker starts on login via XDG autostart
mkdir -p ~/.config/autostart/
if [[ -f "$OMARCHY_PATH/autostart/walker.desktop" ]]; then
    cp "$OMARCHY_PATH/autostart/walker.desktop" ~/.config/autostart/
    echo "walker.desktop copied to autostart"
else
    echo "WARNING: walker.desktop not found in Omarchy, skipping autostart setup"
fi

echo "Base packages installed successfully!"

