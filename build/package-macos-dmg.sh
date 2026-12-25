#!/usr/bin/env bash
set -euo pipefail

# Packages a Godot-exported macOS .zip bundle (containing the universal .app)
# into a mountable MountainsOfMadness-macos-universal.dmg disk image with an
# Applications drag-and-drop symlink.
#
# Usage:
#   build/package-macos-dmg.sh <macos_app_zip> <output_dmg>

MAC_ZIP="${1:?Missing Godot macOS .zip input path}"
OUT_DMG="${2:?Missing output .dmg path}"

if [[ ! -f "${MAC_ZIP}" ]]; then
  echo "Error: macOS archive not found at ${MAC_ZIP}" >&2
  exit 1
fi

STAGE_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "${STAGE_DIR}"
}
trap cleanup EXIT

unzip -q "${MAC_ZIP}" -d "${STAGE_DIR}/dmg_root"

# Ensure macOS bundle executable bits are preserved inside .app/Contents/MacOS
find "${STAGE_DIR}/dmg_root" -path "*.app/Contents/MacOS/*" -type f -exec chmod +x {} + || true
ln -sf /Applications "${STAGE_DIR}/dmg_root/Applications"

mkdir -p "$(dirname "${OUT_DMG}")"

if command -v hdiutil >/dev/null 2>&1; then
  hdiutil create \
    -volname "At the Mountains of Madness" \
    -srcfolder "${STAGE_DIR}/dmg_root" \
    -ov -format UDZO \
    "${OUT_DMG}"
elif command -v genisoimage >/dev/null 2>&1; then
  genisoimage \
    -V "At the Mountains of Madness" \
    -D -R -apple -no-pad \
    -o "${OUT_DMG}" \
    "${STAGE_DIR}/dmg_root"
elif command -v xorriso >/dev/null 2>&1; then
  xorriso -as mkisofs \
    -V "At the Mountains of Madness" \
    -R -J \
    -o "${OUT_DMG}" \
    "${STAGE_DIR}/dmg_root"
else
  echo "Error: Requires hdiutil, genisoimage, or xorriso to build .dmg" >&2
  exit 1
fi

echo "Built macOS universal disk image: ${OUT_DMG}"
