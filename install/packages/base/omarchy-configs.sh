#!/bin/bash
# Install Omarchy configuration packages (fish, zsh, nvim, chromium)

BUILD_DIR="/tmp/omarchy-configs-build"
FAILED_CONFIGS=()

echo "Installing Omarchy configuration packages..."

# Clean and create build directory
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

# ============================================================================
# omarchy-fish
# ============================================================================
install_omarchy_fish() {
    local version="1.1.0"
    local url="https://github.com/omacom-io/omarchy-fish/archive/refs/tags/v${version}.tar.gz"

    echo "Installing omarchy-fish v${version}..."

    cd "$BUILD_DIR" || return 1

    if ! curl -L "$url" -o omarchy-fish.tar.gz; then
        echo "Failed to download omarchy-fish"
        return 1
    fi

    tar -xzf omarchy-fish.tar.gz || return 1
    cd "omarchy-fish-${version}" || return 1

    # Install fzf.fish dependency
    local fzf_version="10.3"
    if ! curl -L "https://github.com/PatrickF1/fzf.fish/archive/refs/tags/v${fzf_version}.tar.gz" -o fzf.fish.tar.gz; then
        echo "Failed to download fzf.fish"
        return 1
    fi
    tar -xzf fzf.fish.tar.gz || return 1

    # Install fzf.fish to vendor directories
    sudo mkdir -p /usr/share/fish/vendor_conf.d
    sudo mkdir -p /usr/share/fish/vendor_functions.d
    sudo mkdir -p /usr/share/fish/vendor_completions.d

    sudo cp "fzf.fish-${fzf_version}/conf.d/"*.fish /usr/share/fish/vendor_conf.d/
    sudo cp "fzf.fish-${fzf_version}/functions/"*.fish /usr/share/fish/vendor_functions.d/
    sudo cp "fzf.fish-${fzf_version}/completions/"*.fish /usr/share/fish/vendor_completions.d/

    # Install omarchy-fish conf.d and functions
    sudo cp conf.d/*.fish /usr/share/fish/vendor_conf.d/
    sudo cp functions/*.fish /usr/share/fish/vendor_functions.d/

    # Install templates and documentation
    sudo mkdir -p /usr/share/omarchy-fish
    sudo cp -r templates LICENSE README.md /usr/share/omarchy-fish/
    sudo cp "fzf.fish-${fzf_version}/LICENSE.md" /usr/share/omarchy-fish/LICENSE.fzf.fish
    sudo cp "fzf.fish-${fzf_version}/README.md" /usr/share/omarchy-fish/README.fzf.fish.md

    # Install setup script
    sudo install -Dm755 bin/omarchy-setup-fish /usr/local/bin/omarchy-setup-fish

    echo "omarchy-fish installed"
    return 0
}

# ============================================================================
# omarchy-zsh
# ============================================================================
install_omarchy_zsh() {
    local version="1.1.0"
    local url="https://github.com/omacom-io/omarchy-zsh/archive/refs/tags/v${version}.tar.gz"

    echo "Installing omarchy-zsh v${version}..."

    cd "$BUILD_DIR" || return 1

    if ! curl -L "$url" -o omarchy-zsh.tar.gz; then
        echo "Failed to download omarchy-zsh"
        return 1
    fi

    tar -xzf omarchy-zsh.tar.gz || return 1
    cd "omarchy-zsh-${version}" || return 1

    # Install config files, functions, templates, and documentation
    sudo mkdir -p /usr/share/omarchy-zsh
    sudo cp -r conf.d functions templates LICENSE README.md /usr/share/omarchy-zsh/

    # Install setup script
    sudo install -Dm755 bin/omarchy-setup-zsh /usr/local/bin/omarchy-setup-zsh

    echo "omarchy-zsh installed"
    return 0
}

# ============================================================================
# omarchy-nvim
# ============================================================================
install_omarchy_nvim() {
    local version="2025.11.20"
    local pkgs_repo="https://github.com/omacom-io/omarchy-pkgs.git"
    local pkgbuild_path="pkgbuilds/omarchy-nvim"

    echo "Installing omarchy-nvim (LazyVim configuration)..."

    cd "$BUILD_DIR" || return 1

    # Clone the omarchy-pkgs repo to get custom configs from PKGBUILD directory
    if ! git clone --depth 1 --filter=blob:none --sparse "$pkgs_repo" omarchy-pkgs; then
        echo "Failed to clone omarchy-pkgs repository"
        return 1
    fi

    cd omarchy-pkgs || return 1
    git sparse-checkout set "$pkgbuild_path"
    cd "$BUILD_DIR" || return 1

    # Set path to custom configs
    NVIM_CONFIGS_DIR="$BUILD_DIR/omarchy-pkgs/$pkgbuild_path"

    # Download LazyVim starter
    if ! curl -L "https://github.com/LazyVim/starter/archive/refs/heads/main.tar.gz" -o lazyvim-starter.tar.gz; then
        echo "Failed to download LazyVim starter"
        return 1
    fi

    tar -xzf lazyvim-starter.tar.gz || return 1

    # Create isolated build environment
    local BUILD_HOME="$BUILD_DIR/build-home"
    export HOME="$BUILD_HOME"
    export XDG_CONFIG_HOME="$HOME/.config"
    export XDG_DATA_HOME="$HOME/.local/share"
    export XDG_STATE_HOME="$HOME/.local/state"
    export XDG_CACHE_HOME="$HOME/.cache"

    mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME"

    # Setup LazyVim starter
    cp -r starter-main "$XDG_CONFIG_HOME/nvim"
    rm -rf "$XDG_CONFIG_HOME/nvim/.git"

    # Copy omarchy custom configs
    if [[ -d "$NVIM_CONFIGS_DIR/lua" ]]; then
        cp -r "$NVIM_CONFIGS_DIR/lua" "$XDG_CONFIG_HOME/nvim/"
        echo "Copied custom Lua configs"
    fi
    if [[ -d "$NVIM_CONFIGS_DIR/plugin" ]]; then
        cp -r "$NVIM_CONFIGS_DIR/plugin" "$XDG_CONFIG_HOME/nvim/"
        echo "Copied custom plugins"
    fi
    if [[ -f "$NVIM_CONFIGS_DIR/lazyvim.json" ]]; then
        cp "$NVIM_CONFIGS_DIR/lazyvim.json" "$XDG_CONFIG_HOME/nvim/"
        echo "Copied LazyVim config"
    fi

    echo "vim.opt.relativenumber = false" >> "$XDG_CONFIG_HOME/nvim/lua/config/options.lua"

    echo "Installing LazyVim plugins (this may take a while)..."
    nvim --headless "+Lazy! sync" "+qa!" || true

    # Install to system location
    sudo mkdir -p /usr/share/omarchy-nvim
    sudo cp -a "$XDG_CONFIG_HOME/nvim" /usr/share/omarchy-nvim/config
    sudo cp -a "$XDG_DATA_HOME/nvim" /usr/share/omarchy-nvim/data

    # Remove site directory contents but keep the directory
    sudo rm -rf /usr/share/omarchy-nvim/data/site/*
    sudo mkdir -p /usr/share/omarchy-nvim/data/site

    # Fix permissions
    sudo chmod -R 755 /usr/share/omarchy-nvim
    sudo find /usr/share/omarchy-nvim -type f -exec chmod 644 {} \;

    # Install setup script if it exists
    if [[ -f "$NVIM_CONFIGS_DIR/omarchy-nvim-setup" ]]; then
        sudo install -Dm755 "$NVIM_CONFIGS_DIR/omarchy-nvim-setup" /usr/local/bin/omarchy-nvim-setup
        echo "Setup script installed to /usr/local/bin/omarchy-nvim-setup"
    fi

    # Reset HOME
    unset HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME

    echo "omarchy-nvim installed"
    return 0
}

# ============================================================================
# omarchy-chromium-bin
# ============================================================================
install_omarchy_chromium() {
    local version="142.0.7444.175"
    local pkgrel="13"
    local arch=$(uname -m)

    # Map architecture names
    if [[ "$arch" == "x86_64" ]]; then
        arch="x86_64"
    elif [[ "$arch" == "aarch64" ]]; then
        arch="aarch64"
    else
        echo "Unsupported architecture for omarchy-chromium: $arch"
        return 1
    fi

    local url="https://github.com/omacom-io/omarchy-chromium/releases/download/v${version}-${pkgrel}/omarchy-chromium-${version}-${pkgrel}-${arch}.pkg.tar.zst"

    echo "Installing omarchy-chromium-bin v${version}-${pkgrel} for ${arch}..."

    cd "$BUILD_DIR" || return 1

    if ! curl -L "$url" -o omarchy-chromium.pkg.tar.zst; then
        echo "Failed to download omarchy-chromium package"
        return 1
    fi

    # Extract the Arch package
    if ! tar -xf omarchy-chromium.pkg.tar.zst; then
        echo "Failed to extract omarchy-chromium package"
        return 1
    fi

    # Copy everything to system (the package contains a usr/ directory)
    if [[ -d usr ]]; then
        sudo cp -r usr/* /usr/
        echo "omarchy-chromium installed"
        return 0
    else
        echo "Invalid omarchy-chromium package structure"
        return 1
    fi
}

# ============================================================================
# Install all config packages
# ============================================================================

install_omarchy_fish || FAILED_CONFIGS+=("omarchy-fish")
install_omarchy_zsh || FAILED_CONFIGS+=("omarchy-zsh")
install_omarchy_nvim || FAILED_CONFIGS+=("omarchy-nvim")
install_omarchy_chromium || FAILED_CONFIGS+=("omarchy-chromium")

# Clean up
echo "Cleaning up build directory..."
rm -rf "$BUILD_DIR"

# Report results
echo ""
echo "Omarchy configuration installation summary:"
TOTAL=4
SUCCESSFUL=$((TOTAL - ${#FAILED_CONFIGS[@]}))
echo "  ✓ Successfully installed: $SUCCESSFUL/$TOTAL packages"

if [ ${#FAILED_CONFIGS[@]} -gt 0 ]; then
    echo "Failed packages:"
    for failed in "${FAILED_CONFIGS[@]}"; do
        echo "    - $failed"
    done
fi

echo "Omarchy configuration installation complete"
