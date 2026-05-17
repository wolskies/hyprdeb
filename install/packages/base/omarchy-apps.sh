#!/bin/bash
# Install Omarchy applications and utilities

BUILD_DIR="/tmp/omarchy-apps-build"
FAILED_APPS=()

echo "Installing Omarchy applications and utilities..."

# Clean and create build directory
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

# ============================================================================
# aether - Omarchy theming application
# ============================================================================
install_aether() {
    local version="2.18.2"
    local url="https://github.com/bjarneo/aether/archive/v${version}.tar.gz"

    echo "Installing aether v${version}..."

    cd "$BUILD_DIR" || return 1

    if ! curl -L "$url" -o aether.tar.gz; then
        echo "Failed to download aether"
        return 1
    fi

    tar -xzf aether.tar.gz || return 1
    cd "aether-${version}" || return 1

    # Install source files
    sudo mkdir -p /usr/share/aether
    sudo cp -r src templates shaders /usr/share/aether/

    # Create launcher script
    sudo tee /usr/local/bin/aether > /dev/null << 'EOF'
#!/bin/bash
cd /usr/share/aether || exit

# Preload GTK4 Layer Shell to fix linking order issue with libwayland
# See: https://github.com/wmww/gtk4-layer-shell/blob/main/linking.md
export LD_PRELOAD=/usr/lib/x86_64-linux-gnu/libgtk4-layer-shell.so

exec gjs -m src/main.js "$@"
EOF
    sudo chmod 755 /usr/local/bin/aether

    # Install desktop entry
    sudo install -Dm644 li.oever.aether.desktop /usr/share/applications/li.oever.aether.desktop

    # Install icon
    sudo install -Dm644 icon.png /usr/share/pixmaps/aether.png

    # Install documentation
    sudo mkdir -p /usr/share/doc/aether
    sudo install -Dm644 README.md /usr/share/doc/aether/README.md

    echo "aether installed"
    return 0
}

# ============================================================================
# hyprshade - Hyprland shade configuration tool
# ============================================================================
install_hyprshade() {
    local version="4.0.1"
    local wheel_url="https://files.pythonhosted.org/packages/source/h/hyprshade/hyprshade-${version}.tar.gz"
    local config_url="https://raw.githubusercontent.com/loqusion/hyprshade/${version}/examples/config.toml"

    echo "Installing hyprshade v${version}..."

    cd "$BUILD_DIR" || return 1

    # Check for required Python tools
    if ! command -v python3 &> /dev/null; then
        echo "Python3 not found, skipping hyprshade"
        return 1
    fi

    # Install using pipx (isolated Python environment)
    if command -v pipx &> /dev/null; then
        echo "Installing hyprshade via pipx..."
        if pipx install "hyprshade==${version}"; then
            # Download example config
            sudo mkdir -p /usr/share/hyprshade/examples
            curl -L "$config_url" -o config.toml && sudo cp config.toml /usr/share/hyprshade/examples/
            echo "hyprshade installed via pipx"
            return 0
        fi
    fi

    # Fallback: Build from source and install manually
    echo "Building hyprshade from source..."

    if ! curl -L "$wheel_url" -o hyprshade.tar.gz; then
        echo "Failed to download hyprshade"
        return 1
    fi

    tar -xzf hyprshade.tar.gz || return 1
    cd "hyprshade-${version}" || return 1

    # Build wheel
    if ! python3 -m build --wheel --no-isolation 2>/dev/null; then
        echo "Failed to build hyprshade (missing python3-build?)"
        return 1
    fi

    # Install wheel
    if sudo python3 -m installer --destdir=/ dist/*.whl 2>/dev/null; then
        # Download example config
        sudo mkdir -p /usr/share/hyprshade/examples
        curl -L "$config_url" -o config.toml && sudo cp config.toml /usr/share/hyprshade/examples/
        echo "hyprshade installed from source"
        return 0
    else
        echo "Failed to install hyprshade wheel (missing python3-installer?)"
        return 1
    fi
}

# ============================================================================
# gpu-screen-recorder - Shadowplay-like screen recorder
# ============================================================================
install_gpu_screen_recorder() {
    local version="r1217.716dc0b"
    local url="https://dec05eba.com/snapshot/gpu-screen-recorder.git.${version}.tar.gz"

    echo "Installing gpu-screen-recorder ${version}..."

    cd "$BUILD_DIR" || return 1

    if ! curl -L "$url" -o gpu-screen-recorder.tar.gz; then
        echo "Failed to download gpu-screen-recorder"
        return 1
    fi

    if ! tar -xzf gpu-screen-recorder.tar.gz; then
        echo "Failed to extract gpu-screen-recorder"
        return 1
    fi

    # Find the extracted directory (tarball may have various directory names)
    # Note: This tarball extracts files directly to current directory (no subdirectory)
    local extracted_dir=""

    # Check if files were extracted directly to current directory
    if [ -f "meson.build" ] && [ -d "src" ]; then
        echo "Tarball extracted to current directory (no subdirectory)"
        extracted_dir="."
    else
        # Try to find a subdirectory (in case tarball structure changes)
        extracted_dir=$(find . -maxdepth 1 -mindepth 1 -type d -newer gpu-screen-recorder.tar.gz -print -quit 2>/dev/null | sed 's|^\./||')

        # Fallback: try common naming patterns
        if [ -z "$extracted_dir" ]; then
            for pattern in "gpu-screen-recorder.git" "gpu-screen-recorder-*" "gpu-screen-recorder*"; do
                extracted_dir=$(find . -maxdepth 1 -type d -name "$pattern" -print -quit 2>/dev/null | sed 's|^\./||')
                [ -n "$extracted_dir" ] && break
            done
        fi
    fi

    if [ -z "$extracted_dir" ] || [ ! -d "$extracted_dir" ]; then
        echo "Failed to find extracted gpu-screen-recorder directory"
        echo "Listing contents of $BUILD_DIR:"
        ls -la
        return 1
    fi

    echo "Found extracted directory: $extracted_dir"

    if ! cd "$extracted_dir"; then
        echo "Failed to change to gpu-screen-recorder directory"
        return 1
    fi

    # Build with meson
    if ! command -v meson &> /dev/null; then
        echo "meson not found, skipping gpu-screen-recorder"
        return 1
    fi

    if ! meson setup build -Dsystemd=true --buildtype=release -Dstrip=true; then
        echo "Failed to configure gpu-screen-recorder"
        return 1
    fi

    if ! meson compile -C build; then
        echo "Failed to build gpu-screen-recorder"
        return 1
    fi

    if ! sudo meson install -C build; then
        echo "Failed to install gpu-screen-recorder"
        return 1
    fi

    # Set capabilities for screen recording (required for gsr-kms-server)
    if command -v setcap &> /dev/null; then
        if ! sudo setcap cap_sys_admin+ep /usr/local/bin/gsr-kms-server; then
            echo "Failed to set capabilities on gsr-kms-server - screen recording may not work"
        fi
    else
        echo "setcap not found - gsr-kms-server may not have required capabilities"
    fi

    echo "gpu-screen-recorder installed"
    return 0
}

# ============================================================================
# tobi-try - Fresh directories for every vibe
# ============================================================================
install_tobi_try() {
    local version="0.1.0"
    local commit="c3693e31e59357ea687a4b3ef0ac937ff653cc93"
    local url="https://raw.githubusercontent.com/tobi/try/${commit}/try.rb"

    echo "Installing tobi-try v${version}..."

    cd "$BUILD_DIR" || return 1

    if ! curl -L "$url" -o try.rb; then
        echo "Failed to download tobi-try"
        return 1
    fi

    # Fix shebang to point to system Ruby
    sed -i '1c#!/usr/bin/ruby' try.rb

    # Install
    sudo install -Dm755 try.rb /usr/local/bin/try

    echo "tobi-try installed"
    return 0
}

# ============================================================================
# ufw-docker - Fix Docker and UFW security flaw
# ============================================================================
install_ufw_docker() {
    local version="250710"
    local url="https://github.com/chaifeng/ufw-docker/archive/refs/tags/${version}.tar.gz"

    echo "Installing ufw-docker ${version}..."

    cd "$BUILD_DIR" || return 1

    if ! curl -L "$url" -o ufw-docker.tar.gz; then
        echo "Failed to download ufw-docker"
        return 1
    fi

    tar -xzf ufw-docker.tar.gz || return 1
    cd "ufw-docker-${version}" || return 1

    # Install license
    sudo mkdir -p /usr/share/licenses/ufw-docker
    sudo install -Dm644 LICENSE /usr/share/licenses/ufw-docker/LICENSE

    # Install script
    sudo install -Dm755 ufw-docker /usr/local/bin/ufw-docker

    echo "ufw-docker installed"
    return 0
}

# ============================================================================
# xdg-terminal-exec - Standard for launching terminal apps
# ============================================================================
install_xdg_terminal_exec() {
    local version="0.14.0"
    local url="https://gitlab.freedesktop.org/Vladimir-csp/xdg-terminal-exec/-/archive/v${version}/xdg-terminal-exec-v${version}.tar.gz"

    echo "Installing xdg-terminal-exec v${version}..."

    cd "$BUILD_DIR" || return 1

    if ! curl -L "$url" -o xdg-terminal-exec.tar.gz; then
        echo "Failed to download xdg-terminal-exec"
        return 1
    fi

    tar -xzf xdg-terminal-exec.tar.gz || return 1
    cd "xdg-terminal-exec-v${version}" || return 1

    # Build
    if ! make; then
        echo "Failed to build xdg-terminal-exec"
        return 1
    fi

    # Install
    if ! sudo make prefix=/usr install; then
        echo "Failed to install xdg-terminal-exec"
        return 1
    fi

    echo "xdg-terminal-exec installed"
    return 0
}

# ============================================================================
# Install all applications
# ============================================================================

install_aether || FAILED_APPS+=("aether")
install_hyprshade || FAILED_APPS+=("hyprshade")
install_gpu_screen_recorder || FAILED_APPS+=("gpu-screen-recorder")
install_tobi_try || FAILED_APPS+=("tobi-try")
install_ufw_docker || FAILED_APPS+=("ufw-docker")
install_xdg_terminal_exec || FAILED_APPS+=("xdg-terminal-exec")

# Clean up
echo "Cleaning up build directory..."
rm -rf "$BUILD_DIR"

# Report results
echo ""
echo "Omarchy applications installation summary:"
TOTAL=6
SUCCESSFUL=$((TOTAL - ${#FAILED_APPS[@]}))
echo "  ✓ Successfully installed: $SUCCESSFUL/$TOTAL packages"

if [ ${#FAILED_APPS[@]} -gt 0 ]; then
    echo "Failed packages:"
    for failed in "${FAILED_APPS[@]}"; do
        echo "    - $failed"
    done
    echo "Some failures are expected if optional dependencies are missing"
fi

echo "Omarchy applications installation complete"
