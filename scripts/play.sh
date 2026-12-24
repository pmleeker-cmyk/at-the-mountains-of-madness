#!/usr/bin/env bash
set -euo pipefail

DIR="$HOME/.mountains-of-madness"
mkdir -p "$DIR"

# Pull the latest game directly from GitHub every time you launch
if curl -fsSL "https://raw.githubusercontent.com/pmleeker-cmyk/at-the-mountains-of-madness/main/src/index.html" -o "$DIR/index.html.tmp"; then
  mv "$DIR/index.html.tmp" "$DIR/index.html"
fi

if [[ ! -f "$DIR/index.html" ]]; then
  echo "Could not download game from GitHub."
  exit 1
fi

if [[ "$OSTYPE" == "darwin"* ]]; then
  open "$DIR/index.html"
else
  xdg-open "$DIR/index.html" >/dev/null 2>&1 || echo "Open $DIR/index.html in your browser"
fi
