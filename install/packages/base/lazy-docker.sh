#!/bin/bash
# Build and install lazydocker from source
# Assumes: golang already installed from base packages

BUILD_DIR="/tmp/lazydocker-build"

# Clean and create build directory
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

# Clone repository
git clone https://github.com/jesseduffield/lazydocker.git "$BUILD_DIR"

# Build lazydocker
cd "$BUILD_DIR"

# Ensure HOME is set for go build (required for GOCACHE)
export HOME="${HOME:-$(getent passwd "$(whoami)" | cut -d: -f6)}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

go build -o lazydocker -trimpath

# Install binary to /usr/local/bin
sudo install -Dm755 lazydocker /usr/local/bin/lazydocker

# Clean up
rm -rf "$BUILD_DIR"
