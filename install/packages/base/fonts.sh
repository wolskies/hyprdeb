#!/bin/bash

echo "Installing HyprDeb additional fonts..."
[[ -z "$HOME" ]] && HOME="$(eval echo ~$USER)"

FONTS_TEMP="/tmp/fonts-install-$$"
mkdir -p "$FONTS_TEMP"
echo "Created temporary directory: $FONTS_TEMP"

FONTS_DIR="$HOME/.local/share/fonts"
mkdir -p "$FONTS_DIR"
echo "Fonts directory: $FONTS_DIR"

echo "Downloading Cascadia Code..."
if ! curl -L -o "$FONTS_TEMP/CascadiaCode.zip" \
    "https://github.com/microsoft/cascadia-code/releases/download/v2407.24/CascadiaCode-2407.24.zip"; then
    echo "ERROR: Failed to download Cascadia Code"
    rm -rf "$FONTS_TEMP"
    exit 1
fi
echo "Cascadia Code downloaded"

echo "Downloading iA Writer Nerd Font..."
if ! curl -L -o "$FONTS_TEMP/iA-Writer.zip" \
    "https://github.com/ryanoasis/nerd-fonts/releases/download/v3.4.0/iA-Writer.zip"; then
    echo "ERROR: Failed to download iA Writer Nerd Font"
    rm -rf "$FONTS_TEMP"
    exit 1
fi
echo "iA Writer Nerd Font downloaded"

echo "Downloading JetBrains Mono Nerd Font..."
if ! curl -L -o "$FONTS_TEMP/JetBrainsMono.zip" \
    "https://github.com/ryanoasis/nerd-fonts/releases/download/v3.4.0/JetBrainsMono.zip"; then
    echo "ERROR: Failed to download JetBrains Mono Nerd Font"
    rm -rf "$FONTS_TEMP"
    exit 1
fi
echo "JetBrains Mono Nerd Font downloaded"

echo "Extracting Cascadia Code..."
unzip -q "$FONTS_TEMP/CascadiaCode.zip" -d "$FONTS_TEMP/CascadiaCode"
find "$FONTS_TEMP/CascadiaCode" -name "*.ttf" -exec cp {} "$FONTS_DIR/" \;
echo "Cascadia Code installed"

echo "Extracting iA Writer Nerd Font..."
unzip -q "$FONTS_TEMP/iA-Writer.zip" -d "$FONTS_TEMP/iA-Writer"
find "$FONTS_TEMP/iA-Writer" -name "*.ttf" -exec cp {} "$FONTS_DIR/" \;
echo "iA Writer Nerd Font installed"

echo "Extracting JetBrains Mono Nerd Font..."
unzip -q "$FONTS_TEMP/JetBrainsMono.zip" -d "$FONTS_TEMP/JetBrainsMono"
find "$FONTS_TEMP/JetBrainsMono" -name "*.ttf" -exec cp {} "$FONTS_DIR/" \;
echo "JetBrains Mono Nerd Font installed"

echo "Cleaning up temporary files..."
rm -rf "$FONTS_TEMP"

echo "Updating font cache..."
fc-cache -fv "$FONTS_DIR"

echo "HyprDeb additional fonts installed successfully!"
