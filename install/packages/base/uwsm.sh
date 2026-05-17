#!/bin/bash
# Build and install Meson-based packages from source

echo "Installing Meson and building Meson packages..."

# Install Meson and Ninja build system
echo "Installing Meson build system..."
if ! sudo apt install -y --no-install-recommends meson ninja-build; then
    echo "ERROR: Failed to install Meson"
    exit 1
fi

# Verify Meson installation
if ! command -v meson &> /dev/null; then
    echo "ERROR: Meson installation failed"
    exit 1
fi

MESON_VERSION=$(meson --version)
echo "Meson ${MESON_VERSION} installed"

# Build directory
MESON_BUILD_DIR="/tmp/hyprdeb-meson-builds"
mkdir -p "$MESON_BUILD_DIR"

# uwsm - Universal Wayland Session Manager
echo "Building uwsm (Universal Wayland Session Manager)..."

UWSM_REPO="https://github.com/Vladimir-csp/uwsm.git"
UWSM_BUILD_PATH="$MESON_BUILD_DIR/uwsm"

# Clone repository
if ! git clone "$UWSM_REPO" "$UWSM_BUILD_PATH"; then
    echo "ERROR: Failed to clone uwsm repository"
    exit 1
fi

cd "$UWSM_BUILD_PATH"

# Checkout latest version tag
echo "Finding latest uwsm version..."
LATEST_TAG=$(git describe --tags --abbrev=0 2>/dev/null || echo "")
if [[ -n "$LATEST_TAG" ]]; then
    echo "Checking out version ${LATEST_TAG}..."
    git checkout "$LATEST_TAG"
else
    echo "No version tag found, building from main branch"
fi

# Install build dependencies
echo "Installing uwsm build dependencies..."
# These are the actual Build-Depends from debian/control plus devscripts for mk-build-deps
# Note: debhelper-compat is provided by debhelper package
UWSM_BUILD_DEPS=(
    devscripts
    debhelper
    dh-python
    python3-all
    meson
    scdoc
    equivs
    build-essential
    fakeroot
)

if ! sudo apt install -y --no-install-recommends "${UWSM_BUILD_DEPS[@]}"; then
    echo "ERROR: Failed to install uwsm build dependencies"
    exit 1
fi

echo "Build dependencies installed"

# Install dependencies from debian/control using mk-build-deps
if [[ -f "debian/control" ]]; then
    echo "Installing additional build dependencies from debian/control..."
    if sudo mk-build-deps --install --remove --tool "sudo apt-get -y" debian/control 2>&1 | tee /tmp/mk-build-deps.log; then
        echo "mk-build-deps completed"
    else
        echo "mk-build-deps had issues, continuing anyway..."
        tail -n 10 /tmp/mk-build-deps.log
    fi
fi

# Use the build-deb.sh script if available
if [[ -x "./build-deb.sh" ]]; then
    echo "Building uwsm .deb package using build-deb.sh..."
    echo "This may take a few minutes..."

    # Set environment for non-interactive installation
    export DEBIAN_FRONTEND=noninteractive
    export APT_LISTCHANGES_FRONTEND=none
    export NEEDRESTART_MODE=a
    export DEB_BUILD_OPTIONS="nocheck"

    # Run build-deb.sh with yes to auto-confirm prompts and capture output
    # Use PIPESTATUS to check build-deb.sh exit code, not yes or tee
    set +e  # Temporarily disable exit on error
    yes 2>/dev/null | ./build-deb.sh 2>&1 | tee /tmp/uwsm-build.log
    BUILD_EXIT_CODE=${PIPESTATUS[1]}  # Get exit code of build-deb.sh (second command in pipe)
    set -e  # Re-enable exit on error

    if [ $BUILD_EXIT_CODE -ne 0 ]; then
        echo "ERROR: Failed to build uwsm .deb package (exit code: $BUILD_EXIT_CODE)"
        echo "ERROR: Build output saved to /tmp/uwsm-build.log"
        echo "Last 50 lines of build output:"
        tail -n 50 /tmp/uwsm-build.log
        echo ""
        echo "To see the full build log, run: cat /tmp/uwsm-build.log"
        unset DEBIAN_FRONTEND APT_LISTCHANGES_FRONTEND NEEDRESTART_MODE DEB_BUILD_OPTIONS
        exit 1
    fi
    unset DEBIAN_FRONTEND APT_LISTCHANGES_FRONTEND NEEDRESTART_MODE DEB_BUILD_OPTIONS
    echo "uwsm .deb package built successfully"

    # Find and install the generated .deb
    # build-deb.sh exports to /tmp/uwsm-build/ when in a git repo
    echo "Searching for generated .deb package..."

    # Search in multiple possible locations
    UWSM_DEB=""
    SEARCH_DIRS=(/tmp/uwsm-build .. . /tmp "$UWSM_BUILD_PATH")

    for search_dir in "${SEARCH_DIRS[@]}"; do
        if [[ -d "$search_dir" ]]; then
            echo "Searching in: $search_dir"
            UWSM_DEB=$(find "$search_dir" -maxdepth 1 -name "uwsm_*.deb" -type f 2>/dev/null | head -n1)
            if [[ -n "$UWSM_DEB" ]]; then
                echo "Found .deb package: $(basename "$UWSM_DEB")"
                echo "Full path: $UWSM_DEB"
                break
            fi
        fi
    done

    if [[ -z "$UWSM_DEB" ]]; then
        echo "ERROR: uwsm .deb package not found after build"
        echo "ERROR: Searched in: ${SEARCH_DIRS[*]}"
        echo "Listing contents of search directories:"
        for search_dir in "${SEARCH_DIRS[@]}"; do
            if [[ -d "$search_dir" ]]; then
                echo "Contents of $search_dir:"
                ls -la "$search_dir" 2>&1 | head -n 20
            fi
        done
        exit 1
    fi

    echo "Installing uwsm package: $UWSM_DEB"
    if ! sudo dpkg -i "$UWSM_DEB"; then
        echo "dpkg install failed, attempting to fix dependencies..."
        if ! sudo apt-get install -f -y; then
            echo "ERROR: Failed to fix dependencies for uwsm"
            exit 1
        fi
    fi
else
    # Fallback to manual meson build
    echo "build-deb.sh not found or not executable, using manual meson build..."
    echo "Building uwsm with Meson..."

    if ! meson setup --prefix=/usr/local -Duuctl=enabled -Dfumon=enabled -Duwsm-app=enabled build; then
        echo "ERROR: Failed to configure uwsm build with meson"
        echo "ERROR: Meson version: $(meson --version)"
        echo "Checking for meson.build file:"
        ls -la meson.build 2>&1 || echo "ERROR: meson.build not found in current directory"
        exit 1
    fi

    echo "Installing uwsm to /usr/local..."
    if ! sudo meson install -C build; then
        echo "ERROR: Failed to install uwsm"
        exit 1
    fi
fi

# Verify installation
echo "Verifying uwsm installation..."
if command -v uwsm &> /dev/null; then
    UWSM_VERSION=$(uwsm --version 2>&1 || echo "unknown")
    echo "uwsm installed successfully: $UWSM_VERSION"
else
    echo "uwsm command not found in PATH after installation"
    echo "This may be normal if it was installed to /usr/local/bin"
    echo "Checking /usr/local/bin:"
    ls -la /usr/local/bin/uwsm* 2>&1 || echo "No uwsm binaries found in /usr/local/bin"
fi

cd - > /dev/null

# Clean up build directory
echo "Cleaning up build directory..."
rm -rf "$MESON_BUILD_DIR"

echo "All Meson packages built and installed successfully"
