#!/usr/bin/env bash
set -euo pipefail

REPO="pmleeker-cmyk/at-the-mountains-of-madness"
APP_DIR="$HOME/.mountains-of-madness-app"
mkdir -p "$APP_DIR"

if [[ "$OSTYPE" == "darwin"* ]]; then
  ZIP="$APP_DIR/Mountains-of-Madness-mac.zip"
  URL="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" | grep -oE 'https://[^"]+-mac\.zip' | head -n1)"
  if [[ -z "$URL" ]]; then
    echo "Could not find macOS app release on GitHub yet."
    exit 1
  fi
  echo "Downloading native macOS desktop app..."
  curl -fsSL "$URL" -o "$ZIP"
  rm -rf "$APP_DIR/unpacked"
  mkdir -p "$APP_DIR/unpacked"
  unzip -q "$ZIP" -d "$APP_DIR/unpacked"
  APP_SRC="$(find "$APP_DIR/unpacked" -maxdepth 2 -name "*.app" | head -n1)"
  DEST="$HOME/Applications/Mountains of Madness.app"
  mkdir -p "$HOME/Applications"
  rm -rf "$DEST"
  cp -R "$APP_SRC" "$DEST"
  xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true
  echo "Installed to: $DEST"
  echo "Launching Mountains of Madness (auto-updates from GitHub on every reopen)..."
  open "$DEST"
else
  BIN="$APP_DIR/Mountains-of-Madness.AppImage"
  URL="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" | grep -oE 'https://[^"]+\.AppImage' | head -n1)"
  if [[ -z "$URL" ]]; then
    echo "Could not find Linux AppImage release on GitHub yet."
    exit 1
  fi
  echo "Downloading native Linux desktop app..."
  curl -fsSL "$URL" -o "$BIN"
  chmod +x "$BIN"
  echo "Installed to: $BIN"
  echo "Launching Mountains of Madness (auto-updates from GitHub on every reopen)..."
  "$BIN" >/dev/null 2>&1 &
fi
