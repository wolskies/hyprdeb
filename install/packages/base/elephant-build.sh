#!/bin/bash
# Build and install elephant + all required plugins from source
# Assumes: golang already installed from base packages

ELEPHANT_VERSION="2.16.1"
ELEPHANT_URL="https://github.com/abenz1267/elephant/archive/refs/tags/v${ELEPHANT_VERSION}.tar.gz"
BUILD_DIR="/tmp/elephant-build"

# Clean and create build directory
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

# Download and extract source
curl -L "$ELEPHANT_URL" -o "$BUILD_DIR/elephant.tar.gz"
tar -xzf "$BUILD_DIR/elephant.tar.gz" -C "$BUILD_DIR"
ELEPHANT_SRC="$BUILD_DIR/elephant-${ELEPHANT_VERSION}"

# Build main elephant binary
cd "$ELEPHANT_SRC/cmd/elephant"

# Ensure HOME is set for go build (required for GOCACHE)
export HOME="${HOME:-$(getent passwd "$(whoami)" | cut -d: -f6)}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

go build -buildvcs=false -o elephant -trimpath

# Install binary
sudo install -Dm755 elephant -t /usr/local/bin/

# Build and install plugins
PLUGINS=(bluetooth calc clipboard desktopapplications files menus providerlist runner symbols todo unicode websearch)
sudo mkdir -p /etc/xdg/elephant/providers

for plugin in "${PLUGINS[@]}"; do
    PLUGIN_DIR="$ELEPHANT_SRC/internal/providers/$plugin"
    [[ -d "$PLUGIN_DIR" ]] || continue

    cd "$PLUGIN_DIR"
    go build -buildvcs=false -buildmode=plugin -trimpath && \
        sudo install -Dm755 "${plugin}.so" -t /etc/xdg/elephant/providers/
done

# Install license
sudo install -Dm644 "$ELEPHANT_SRC/LICENSE" -t /usr/local/share/licenses/elephant/

# Clean up
rm -rf "$BUILD_DIR"
