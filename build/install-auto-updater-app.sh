#!/usr/bin/env bash
set -euo pipefail

# Installs a clickable desktop application for At the Mountains of Madness
# that automatically pulls the latest updates from GitHub before launching.
#
# Supports:
#   - macOS: creates ~/Applications/At the Mountains of Madness.app (with icon)
#   - Linux: installs ~/.local/share/applications/mountains-of-madness-latest.desktop

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
RUNNER="${REPO_DIR}/build/play-latest.sh"
ICON_PNG="${REPO_DIR}/icon.png"

chmod +x "${RUNNER}"

OS_NAME="$(uname -s)"
if [[ "${OS_NAME}" == "Darwin" ]]; then
  APP_DIR="${INSTALL_APPS_DIR:-${HOME}/Applications}/At the Mountains of Madness.app"
  MACOS_DIR="${APP_DIR}/Contents/MacOS"
  RES_DIR="${APP_DIR}/Contents/Resources"
  mkdir -p "${MACOS_DIR}" "${RES_DIR}"

  # Build .icns icon from icon.png if sips & iconutil are available
  ICON_KEY=""
  if [[ -f "${ICON_PNG}" ]] && command -v sips >/dev/null 2>&1 && command -v iconutil >/dev/null 2>&1; then
    ICONSET_TMP="$(mktemp -d)/AppIcon.iconset"
    mkdir -p "${ICONSET_TMP}"
    for sz in 16 32 128 256 512; do
      sips -z "${sz}" "${sz}" "${ICON_PNG}" --out "${ICONSET_TMP}/icon_${sz}x${sz}.png" >/dev/null 2>&1 || true
      sz2=$((sz * 2))
      sips -z "${sz2}" "${sz2}" "${ICON_PNG}" --out "${ICONSET_TMP}/icon_${sz}x${sz}@2x.png" >/dev/null 2>&1 || true
    done
    if iconutil -c icns "${ICONSET_TMP}" -o "${RES_DIR}/AppIcon.icns" >/dev/null 2>&1; then
      ICON_KEY="<key>CFBundleIconFile</key><string>AppIcon</string>"
    fi
    rm -rf "$(dirname "${ICONSET_TMP}")"
  fi

  cat > "${APP_DIR}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>At the Mountains of Madness</string>
  <key>CFBundleDisplayName</key>
  <string>At the Mountains of Madness</string>
  <key>CFBundleIdentifier</key>
  <string>com.pmleeker.mountainsofmadness.launcher</string>
  <key>CFBundleVersion</key>
  <string>1.0</string>
  <key>CFBundleExecutable</key>
  <string>launcher</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  ${ICON_KEY}
</dict>
</plist>
EOF

  cat > "${MACOS_DIR}/launcher" <<EOF
#!/usr/bin/env bash
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:\${PATH}"
export MOM_REPO_DIR="${REPO_DIR}"
exec "${RUNNER}"
EOF
  chmod +x "${MACOS_DIR}/launcher"

  echo "Installed macOS app: ${APP_DIR}"
  echo "You can drag it to your Dock or launch it from Spotlight / ~/Applications."
else
  DESKTOP_DIR="${XDG_DATA_HOME:-${HOME}/.local/share}/applications"
  DESKTOP_FILE="${DESKTOP_DIR}/mountains-of-madness-latest.desktop"
  mkdir -p "${DESKTOP_DIR}"

  cat > "${DESKTOP_FILE}" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=At the Mountains of Madness
GenericName=Auto-Updating Lovecraftian Survival
Comment=Pulls latest GitHub updates and launches At the Mountains of Madness in Godot 4.8
Path=${REPO_DIR}
Exec="${RUNNER}"
Icon=${ICON_PNG}
Terminal=false
Categories=Game;ActionGame;AdventureGame;
Keywords=Lovecraft;Miskatonic;Antarctica;Godot;
StartupNotify=true
StartupWMClass=At the Mountains of Madness
EOF
  chmod 644 "${DESKTOP_FILE}"

  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "${DESKTOP_DIR}" >/dev/null 2>&1 || true
  fi

  echo "Installed Linux desktop app: ${DESKTOP_FILE}"
  echo "Launcher script: ${RUNNER}"
fi
