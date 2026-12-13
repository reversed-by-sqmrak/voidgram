#!/bin/sh
# Independent script to install ldid on macOS / OS X without Homebrew

set -e

echo "=== Installing ldid for macOS ==="

DEST_DIR="/usr/local/bin"
if [ ! -w "$DEST_DIR" ]; then
    DEST_DIR="$HOME/theos/bin"
fi

mkdir -p "$DEST_DIR"
TARGET="$DEST_DIR/ldid"

ARCH="$(uname -m)"
if [ "$ARCH" = "arm64" ]; then
    URL="https://github.com/ProcursusTeam/ldid/releases/download/v2.1.5-procursus7/ldid_macosx_arm64"
else
    URL="https://github.com/ProcursusTeam/ldid/releases/download/v2.1.5-procursus7/ldid_macosx_x86_64"
fi

echo "Downloading ldid from Procursus releases..."
if command -v curl >/dev/null 2>&1; then
    curl -sSL -o "$TARGET" "$URL"
elif command -v wget >/dev/null 2>&1; then
    wget -q -O "$TARGET" "$URL"
else
    echo "Error: Neither curl nor wget is available." >&2
    exit 1
fi

chmod +x "$TARGET"
echo "Done! ldid successfully installed to: $TARGET"
