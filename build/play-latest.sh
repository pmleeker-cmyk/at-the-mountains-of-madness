#!/usr/bin/env bash
set -euo pipefail

# Auto-updating launcher for Notes from the Northwing.
# Pulls the latest main branch from GitHub, then launches the game in Godot 4.8.

REPO_URL="https://github.com/pmleeker-cmyk/at-the-mountains-of-madness.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -n "${MOM_REPO_DIR:-}" && -d "${MOM_REPO_DIR}/.git" ]]; then
  REPO_DIR="${MOM_REPO_DIR}"
elif [[ -f "${SCRIPT_DIR}/../project.godot" ]]; then
  REPO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
else
  REPO_DIR="${HOME}/Games/at-the-mountains-of-madness"
  if [[ ! -d "${REPO_DIR}/.git" ]]; then
    mkdir -p "$(dirname "${REPO_DIR}")"
    git clone "${REPO_URL}" "${REPO_DIR}"
  fi
fi

cd "${REPO_DIR}"

# Optional CLI flags:
#   --rollback [tag]  Check out a known-good tag (default: baseline-study-v1) before launching
#   --latest          Return to main and pull the newest updates before launching
ROLLBACK_TAG=""
RETURN_LATEST=0
if [[ "${1:-}" == "--rollback" ]]; then
  ROLLBACK_TAG="${2:-baseline-study-v1}"
elif [[ "${1:-}" == "--latest" ]]; then
  RETURN_LATEST=1
fi

# Migrate saves/settings/archive from legacy "At the Mountains of Madness" userdata folder on first launch
migrate_legacy_saves() {
  local base_dir=""
  if [[ "$(uname -s)" == "Darwin" ]]; then
    base_dir="${HOME}/Library/Application Support/Godot/app_userdata"
  else
    base_dir="${XDG_DATA_HOME:-${HOME}/.local/share}/godot/app_userdata"
  fi
  local old_dir="${base_dir}/At the Mountains of Madness"
  local new_dir="${base_dir}/Notes from the Northwing"
  if [[ -d "${old_dir}" ]]; then
    mkdir -p "${new_dir}"
    for fname in save_run.json archive.json settings.json; do
      if [[ -f "${old_dir}/${fname}" && ! -f "${new_dir}/${fname}" ]]; then
        cp "${old_dir}/${fname}" "${new_dir}/${fname}" || true
      fi
    done
  fi
}
migrate_legacy_saves

# Pull latest updates from GitHub (fast-forward only; safe if offline or dirty)
PULLED_NEW=0
if command -v git >/dev/null 2>&1 && [[ -d "${REPO_DIR}/.git" ]]; then
  if [[ -n "${ROLLBACK_TAG}" ]]; then
    git fetch --tags origin >/dev/null 2>&1 || true
    git checkout "${ROLLBACK_TAG}" >/dev/null 2>&1 || true
    PULLED_NEW=1
  else
    if [[ "${RETURN_LATEST}" == "1" ]]; then
      git checkout main >/dev/null 2>&1 || true
    fi
    CURRENT_BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")"
    if [[ "${CURRENT_BRANCH}" == "main" ]] && git diff --quiet && git diff --cached --quiet; then
      BEFORE_REV="$(git rev-parse HEAD 2>/dev/null || echo "")"
      git pull --ff-only origin main >/dev/null 2>&1 || true
      AFTER_REV="$(git rev-parse HEAD 2>/dev/null || echo "")"
      if [[ -n "${BEFORE_REV}" && "${BEFORE_REV}" != "${AFTER_REV}" ]]; then
        PULLED_NEW=1
      fi
    fi
  fi
fi

find_godot() {
  if [[ -n "${GODOT_BIN:-}" && -x "${GODOT_BIN}" ]]; then
    echo "${GODOT_BIN}"
    return 0
  fi
  for cmd in godot godot4 godot-4; do
    if command -v "${cmd}" >/dev/null 2>&1; then
      command -v "${cmd}"
      return 0
    fi
  done
  local candidates=(
    "/Applications/Godot.app/Contents/MacOS/Godot"
    "/Applications/Godot_mono.app/Contents/MacOS/Godot"
    "${HOME}/Applications/Godot.app/Contents/MacOS/Godot"
    "${HOME}/.local/godot/Godot_v4.8-stable_linux.x86_64"
    "${HOME}/.local/bin/godot"
  )
  for c in "${candidates[@]}"; do
    if [[ -x "${c}" ]]; then
      echo "${c}"
      return 0
    fi
  done
  # Glob for versioned Godot 4.8 apps on macOS or Linux
  shopt -s nullglob
  for app in /Applications/Godot*.app/Contents/MacOS/Godot "${HOME}"/Applications/Godot*.app/Contents/MacOS/Godot "${HOME}"/.local/godot/Godot*; do
    if [[ -x "${app}" ]]; then
      echo "${app}"
      shopt -u nullglob
      return 0
    fi
  done
  shopt -u nullglob
  return 1
}

GODOT_EXEC="$(find_godot || true)"
if [[ -z "${GODOT_EXEC}" ]]; then
  MSG="Godot 4.8 was not found. Install Godot 4.8 (in /Applications/Godot.app or on PATH), or set GODOT_BIN."
  echo "Error: ${MSG}" >&2
  if [[ "$(uname -s)" == "Darwin" ]] && command -v osascript >/dev/null 2>&1; then
    osascript -e "display dialog \"${MSG}\" with title \"Notes from the Northwing\" buttons {\"OK\"} default button \"OK\" with icon caution" >/dev/null 2>&1 || true
  elif command -v zenity >/dev/null 2>&1; then
    zenity --error --title="Notes from the Northwing" --text="${MSG}" >/dev/null 2>&1 || true
  fi
  exit 1
fi

# Refresh Godot's global class_name cache whenever new scripts are pulled or cache is stale
CLASS_CACHE="${REPO_DIR}/.godot/global_script_class_cache.cfg"
NEEDS_IMPORT="${PULLED_NEW}"
if [[ ! -f "${CLASS_CACHE}" ]]; then
  NEEDS_IMPORT=1
elif [[ -n "$(find "${REPO_DIR}/scripts" -name '*.gd' -newer "${CLASS_CACHE}" -print -quit 2>/dev/null || true)" ]]; then
  NEEDS_IMPORT=1
fi
if [[ "${NEEDS_IMPORT}" == "1" ]]; then
  "${GODOT_EXEC}" --headless --path "${REPO_DIR}" --import --quit >/dev/null 2>&1 || true
fi

exec "${GODOT_EXEC}" --path "${REPO_DIR}"
