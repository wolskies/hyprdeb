#!/bin/bash

# Use the installation directory as our safe working directory
SCRIPT_START_DIR="$HYPRDEB_INSTALL"
cd "$SCRIPT_START_DIR" || {
    echo "Error: Failed to change to installation directory: $SCRIPT_START_DIR"
    exit 1
}

build_rust_package() {
    local name="$1"
    local repo="$2"
    local bin_name="${3:-$name}"  # Binary name defaults to package name if not specified

    echo "Building ${name}..."

    local build_path="$RUST_BUILD_DIR/$name"

    # Clone repository
    if ! git clone "$repo" "$build_path"; then
        echo "ERROR: Failed to clone ${name} repository"
        return 1
    fi

    cd "$build_path" || {
        echo "ERROR: Failed to change to build directory for ${name}"
        cd "$SCRIPT_START_DIR"
        return 1
    }

    # Build with cargo
    echo "Compiling ${name} (this may take a few minutes)..."
    if ! cargo build --release; then
        echo "ERROR: Failed to build ${name}"
        cd "$SCRIPT_START_DIR"
        return 1
    fi

    # Install binary to /usr/local/bin
    if ! sudo install -Dm755 "target/release/${bin_name}" "/usr/local/bin/${bin_name}"; then
        echo "ERROR: Failed to install ${name}"
        cd "$SCRIPT_START_DIR"
        return 1
    fi

    echo "${name} built and installed successfully"
    cd "$SCRIPT_START_DIR"

    # Clean up this package's build directory to save space
    echo "Cleaning up ${name} build directory..."
    rm -rf "$build_path"

    return 0
}

echo "Configuring Rust and Cargo..."
if ! command -v rustup &> /dev/null; then
    echo "ERROR: Rustup not found - should have been installed from base packages"
    exit 1
fi
echo "Ensuring Rust stable toolchain is installed..."
rustup default stable
export PATH="$HOME/.cargo/bin:$PATH"

if ! command -v rustc &> /dev/null; then
    echo "ERROR: Rust compiler (rustc) not found after rustup setup"
    exit 1
fi

if ! command -v cargo &> /dev/null; then
    echo "ERROR: Cargo not found after rustup setup"
    exit 1
fi

RUST_VERSION=$(rustc --version | awk '{print $2}')
CARGO_VERSION=$(cargo --version | awk '{print $2}')

echo "Rust ${RUST_VERSION} installed"
echo "Cargo ${CARGO_VERSION} installed"
echo "Installing Rust build dependencies..."

RUST_BUILD_DEPS=(
    pkg-config
    libdbus-1-dev
    libxkbcommon-dev
    libgtk-4-dev
    libadwaita-1-dev
    libssl-dev
    libpoppler-glib-dev
    libpipewire-0.3-dev
    protobuf-compiler
    clang
)

if ! sudo apt install -y --no-install-recommends "${RUST_BUILD_DEPS[@]}"; then
    echo "ERROR: Failed to install Rust build dependencies"
    exit 1
fi

echo "Rust build dependencies installed"
echo "Building Rust packages from source..."
RUST_BUILD_DIR="$HYPRDEB_PATH/rust-builds"
mkdir -p "$RUST_BUILD_DIR"

# bluetui - Bluetooth TUI manager
build_rust_package "bluetui" "https://github.com/pythops/bluetui.git"

# impala - WiFi TUI manager
build_rust_package "impala" "https://github.com/pythops/impala.git"

# satty - Screenshot annotation tool
build_rust_package "satty" "https://github.com/gabm/satty.git"

# usage - CLI specification tool
build_rust_package "usage" "https://github.com/jdx/usage.git"

# wayfreeze - Wayland screen freezer
build_rust_package "wayfreeze" "https://github.com/Jappie3/wayfreeze.git"

# tzupdate - Timezone updater
build_rust_package "tzupdate" "https://github.com/cdown/tzupdate.git"

# walker - Wayland application launcher
build_rust_package "walker" "https://github.com/abenz1267/walker.git"

# wiremix - TUI audio mixer for PipeWire
build_rust_package "wiremix" "https://github.com/tsowell/wiremix.git"

# Clean up build directory
echo "Cleaning up build directory..."
rm -rf "$RUST_BUILD_DIR"

echo "All Rust packages built and installed successfully"