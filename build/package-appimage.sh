#!/usr/bin/env bash
set -euo pipefail

# Packages the standalone Godot 4.8 Linux x86_64 binary into a single-file
# MountainsOfMadness-linux-x86_64.AppImage (or validates AppDir assembly with --appdir-only).
#
# Usage:
#   build/package-appimage.sh [--appdir-only] <binary_path> <icon_path> <output_path>

APPDIR_ONLY=0
if [[ "${1:-}" == "--appdir-only" ]]; then
  APPDIR_ONLY=1
  shift
fi

BIN_PATH="${1:?Missing Linux binary path}"
ICON_PATH="${2:?Missing icon.png path}"
OUT_PATH="${3:?Missing output .AppImage (or AppDir) path}"

if [[ ! -f "${BIN_PATH}" ]]; then
  echo "Error: Linux binary not found at ${BIN_PATH}" >&2
  exit 1
fi
if [[ ! -f "${ICON_PATH}" ]]; then
  echo "Error: Icon not found at ${ICON_PATH}" >&2
  exit 1
fi

WORK_ROOT="$(mktemp -d)"
cleanup() {
  if [[ "${APPDIR_ONLY}" -eq 0 ]]; then
    rm -rf "${WORK_ROOT}"
  fi
}
trap cleanup EXIT

if [[ "${APPDIR_ONLY}" -eq 1 ]]; then
  rm -rf "${OUT_PATH}"
  APPDIR="${OUT_PATH}"
else
  APPDIR="${WORK_ROOT}/MountainsOfMadness.AppDir"
fi

mkdir -p \
  "${APPDIR}/usr/bin" \
  "${APPDIR}/usr/share/applications" \
  "${APPDIR}/usr/share/icons/hicolor/256x256/apps"

cp "${BIN_PATH}" "${APPDIR}/usr/bin/MountainsOfMadness.x86_64"
chmod +x "${APPDIR}/usr/bin/MountainsOfMadness.x86_64"

cp "${ICON_PATH}" "${APPDIR}/mountains-of-madness.png"
cp "${ICON_PATH}" "${APPDIR}/.DirIcon"
cp "${ICON_PATH}" "${APPDIR}/usr/share/icons/hicolor/256x256/apps/mountains-of-madness.png"

cat > "${APPDIR}/mountains-of-madness.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=At the Mountains of Madness
GenericName=Antarctic Cosmic Horror Survival
Comment=100% Native Godot 4.8 2.5D Survival-Horror Expedition
Exec=MountainsOfMadness.x86_64
Icon=mountains-of-madness
Terminal=false
Categories=Game;ActionGame;AdventureGame;
Keywords=Lovecraft;Horror;Antarctica;Godot;
StartupNotify=true
StartupWMClass=At the Mountains of Madness
X-AppImage-Version=6.12.0
EOF

cp "${APPDIR}/mountains-of-madness.desktop" "${APPDIR}/usr/share/applications/mountains-of-madness.desktop"

cat > "${APPDIR}/AppRun" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "${HERE}/usr/bin/MountainsOfMadness.x86_64" "$@"
EOF
chmod +x "${APPDIR}/AppRun"

if [[ "${APPDIR_ONLY}" -eq 1 ]]; then
  rm -rf "${WORK_ROOT}"
  test -x "${APPDIR}/AppRun"
  test -x "${APPDIR}/usr/bin/MountainsOfMadness.x86_64"
  test -f "${APPDIR}/mountains-of-madness.desktop"
  test -f "${APPDIR}/mountains-of-madness.png"
  echo "Verified AppDir structure at: ${APPDIR}"
  exit 0
fi

APPIMAGETOOL=""
if command -v appimagetool >/dev/null 2>&1; then
  APPIMAGETOOL="$(command -v appimagetool)"
else
  APPIMAGETOOL="${WORK_ROOT}/appimagetool-x86_64.AppImage"
  APPIMAGETOOL_VERSION="1.9.1"
  APPIMAGETOOL_SHA256="ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0"
  curl -fsSL "https://github.com/AppImage/appimagetool/releases/download/${APPIMAGETOOL_VERSION}/appimagetool-x86_64.AppImage" \
    -o "${APPIMAGETOOL}"
  echo "${APPIMAGETOOL_SHA256}  ${APPIMAGETOOL}" | sha256sum -c -
  chmod +x "${APPIMAGETOOL}"
fi

mkdir -p "$(dirname "${OUT_PATH}")"
ARCH=x86_64 "${APPIMAGETOOL}" --appimage-extract-and-run "${APPDIR}" "${OUT_PATH}"
chmod +x "${OUT_PATH}"
echo "Built single-file Linux AppImage: ${OUT_PATH}"
