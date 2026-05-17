#!/bin/bash
# Configure additional APT repositories for third-party packages

echo "Configuring additional APT repositories..."

# Create keyrings directory
if ! sudo install -m 0755 -d /etc/apt/keyrings; then
    echo "ERROR: Failed to create keyrings directory"
    exit 1
fi

# ========================================
# Mise Repository
# ========================================
echo "Adding Mise repository..."

if ! curl -fSs https://mise.jdx.dev/gpg-key.pub | sudo tee /etc/apt/keyrings/mise-archive-keyring.pub > /dev/null; then
    echo "ERROR: Failed to add Mise GPG key"
    exit 1
fi

sudo tee /etc/apt/sources.list.d/mise.sources > /dev/null <<EOF
Types: deb
URIs: https://mise.jdx.dev/deb
Suites: stable
Components: main
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/mise-archive-keyring.pub
EOF

echo "Mise repository configured"

# Install pinned version of mise to match Omarchy's Arch package version
# Omarchy uses Arch package mise 2025.11.3-1. Pinning to same version to avoid
# bugs in newer versions (2025.12.5 has node@latest resolution bug)
# See: https://gitlab.wolskinet.com/hyprdeb/hyprdeb-install/-/issues/XXX
MISE_VERSION="2025.11.3"
MISE_DEB_URL="https://mise.jdx.dev/deb/pool/main/mise_${MISE_VERSION}_amd64.deb"
MISE_DEB_PATH="/tmp/mise_${MISE_VERSION}_amd64.deb"

echo "Installing mise ${MISE_VERSION}..."
if ! curl -fSL "$MISE_DEB_URL" -o "$MISE_DEB_PATH"; then
    echo "ERROR: Failed to download mise ${MISE_VERSION}"
    exit 1
fi

if ! sudo dpkg -i "$MISE_DEB_PATH"; then
    echo "ERROR: Failed to install mise ${MISE_VERSION}"
    exit 1
fi

# Hold the package to prevent automatic upgrades
sudo apt-mark hold mise
echo "Mise ${MISE_VERSION} installed and held at this version"

rm -f "$MISE_DEB_PATH"

# ========================================
# Ghostty Repository
# ========================================
echo "Adding Ghostty repository..."

if ! curl -sS https://debian.griffo.io/EA0F721D231FDD3A0A17B9AC7808B4DD62C41256.asc | sudo gpg --dearmor --yes -o /etc/apt/trusted.gpg.d/debian.griffo.io.gpg; then
    echo "ERROR: Failed to add Ghostty GPG key"
    exit 1
fi

sudo tee /etc/apt/sources.list.d/ghostty.sources > /dev/null <<EOF
Types: deb
URIs: https://debian.griffo.io/apt
Suites: sid
Components: main
Signed-By: /etc/apt/trusted.gpg.d/debian.griffo.io.gpg
EOF

echo "Ghostty repository configured"

# ========================================
# Update Package Lists
# ========================================
echo "Updating package lists..."
if ! sudo apt update; then
    echo "ERROR: Failed to update package lists after adding repositories"
    exit 1
fi

echo "All additional repositories configured successfully"
