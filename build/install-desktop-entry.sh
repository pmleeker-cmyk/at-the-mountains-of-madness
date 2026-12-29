#!/usr/bin/env bash
set -euo pipefail

# Installs or updates the Linux desktop launcher for Notes from the Northwing
# directly from an extracted NotesFromTheNorthwing-linux-x86_64.tar.gz directory.

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXEC_PATH="${APP_DIR}/NotesFromTheNorthwing.x86_64"
ICON_PATH="${APP_DIR}/icon.png"

if [[ ! -f "${EXEC_PATH}" ]]; then
  echo "Error: ${EXEC_PATH} not found. Run this script inside the extracted game folder." >&2
  exit 1
fi

chmod +x "${EXEC_PATH}"

DESKTOP_DIR="${XDG_DATA_HOME:-${HOME}/.local/share}/applications"
# Keeps its original file name so reinstalling replaces an older launcher instead of adding a second one.
DESKTOP_FILE="${DESKTOP_DIR}/mountains-of-madness.desktop"

mkdir -p "${DESKTOP_DIR}"

cat > "${DESKTOP_FILE}" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=Notes from the Northwing
GenericName=Antarctic Cosmic Horror Survival
Comment=100% Native Godot 4.8 2.5D Survival-Horror Expedition
Path=${APP_DIR}
Exec="${EXEC_PATH}"
Icon=${ICON_PATH}
Terminal=false
Categories=Game;ActionGame;AdventureGame;
Keywords=Lovecraft;Horror;Antarctica;Godot;
StartupNotify=true
StartupWMClass=Notes from the Northwing
EOF

chmod 644 "${DESKTOP_FILE}"

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "${DESKTOP_DIR}" >/dev/null 2>&1 || true
fi

echo "Installed desktop launcher: ${DESKTOP_FILE}"
echo "Executable: ${EXEC_PATH}"
