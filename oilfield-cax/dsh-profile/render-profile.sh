#!/usr/bin/env bash
set -euo pipefail

# One-time starter seed renderer for ~/.dsh/profiles/desktop/.
# DSH owns and mutates these files at runtime; this script NEVER symlinks into Nix store
# and NEVER overwrites existing files unless --force is explicitly passed.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FORCE=0
TARGET_DIR="${HOME}/.dsh/profiles/desktop"
OILFIELD_CAX_HOME="${OILFIELD_CAX_HOME:-${HOME}/oilfield-cax}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --force) FORCE=1; shift ;;
    --target) TARGET_DIR="$2"; shift 2 ;;
    --cax-home) OILFIELD_CAX_HOME="$2"; shift 2 ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

OILFIELD_CAX_MCP_BIN="${OILFIELD_CAX_MCP_BIN:-$(command -v oilfield-cax-mcp || echo "${OILFIELD_CAX_HOME}/bin/oilfield-cax-mcp")}"
CHROMIUM_BIN="${PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH:-$(command -v chromium || command -v chromium-browser || echo "/run/current-system/sw/bin/chromium")}"
QMD_BIN="${QMD_BIN:-$(command -v qmd || echo "${OILFIELD_CAX_HOME}/npm-global/bin/qmd")}"
UV_BIN="${UV_BIN:-$(command -v uv || echo "/run/current-system/sw/bin/uv")}"
NPX_BIN="${NPX_BIN:-$(command -v npx || echo "/run/current-system/sw/bin/npx")}"

flag_for_exec() {
  if [[ -x "$1" ]]; then echo "false"; else echo "true"; fi
}

QMD_DISABLED="$(flag_for_exec "${QMD_BIN}")"
PLAYWRIGHT_DISABLED="true"
if [[ -x "${NPX_BIN}" && -x "${CHROMIUM_BIN}" ]]; then
  PLAYWRIGHT_DISABLED="false"
fi
BUILD123D_DISABLED="$(flag_for_exec "${OILFIELD_CAX_HOME}/.venv-build123d/bin/build123d-mcp")"
FREECAD_DISABLED="true"
CALCULIX_DISABLED="$(flag_for_exec "${OILFIELD_CAX_HOME}/.venv-calculix/bin/mcp-calculix")"
PARAVIEW_DISABLED="$(flag_for_exec "${OILFIELD_CAX_HOME}/.venv-paraview/bin/paraview-mcp")"
BLENDER_DISABLED="true"
MINERU_DISABLED="$(flag_for_exec "${OILFIELD_CAX_HOME}/.venv-mineru/bin/mineru-mcp")"

mkdir -p "${TARGET_DIR}"

render_file() {
  local src="$1" dst="$2"
  sed \
    -e "s|@HOME@|${HOME}|g" \
    -e "s|@OILFIELD_CAX_HOME@|${OILFIELD_CAX_HOME}|g" \
    -e "s|@OILFIELD_CAX_MCP_BIN@|${OILFIELD_CAX_MCP_BIN}|g" \
    -e "s|@CHROMIUM_BIN@|${CHROMIUM_BIN}|g" \
    -e "s|@QMD_BIN@|${QMD_BIN}|g" \
    -e "s|@UV_BIN@|${UV_BIN}|g" \
    -e "s|@NPX_BIN@|${NPX_BIN}|g" \
    -e "s|@QMD_DISABLED@|${QMD_DISABLED}|g" \
    -e "s|@PLAYWRIGHT_DISABLED@|${PLAYWRIGHT_DISABLED}|g" \
    -e "s|@BUILD123D_DISABLED@|${BUILD123D_DISABLED}|g" \
    -e "s|@FREECAD_DISABLED@|${FREECAD_DISABLED}|g" \
    -e "s|@CALCULIX_DISABLED@|${CALCULIX_DISABLED}|g" \
    -e "s|@PARAVIEW_DISABLED@|${PARAVIEW_DISABLED}|g" \
    -e "s|@BLENDER_DISABLED@|${BLENDER_DISABLED}|g" \
    -e "s|@MINERU_DISABLED@|${MINERU_DISABLED}|g" \
    "${src}" > "${dst}"
  chmod 644 "${dst}"
}

if [[ ! -f "${TARGET_DIR}/package.json" || "${FORCE}" -eq 1 ]]; then
  cp "${SCRIPT_DIR}/package.json.template" "${TARGET_DIR}/package.json"
  chmod 644 "${TARGET_DIR}/package.json"
  echo "[OK] Seeded mutable starter ${TARGET_DIR}/package.json (managed by DSH from now on)"
else
  echo "[SKIP] ${TARGET_DIR}/package.json already exists (managed by DSH)"
fi

if [[ ! -f "${TARGET_DIR}/cordis.patch.yml" || "${FORCE}" -eq 1 ]]; then
  render_file "${SCRIPT_DIR}/cordis.patch.yml.template" "${TARGET_DIR}/cordis.patch.yml"
  echo "[OK] Seeded mutable starter ${TARGET_DIR}/cordis.patch.yml (managed by DSH from now on)"
else
  echo "[SKIP] ${TARGET_DIR}/cordis.patch.yml already exists (managed by DSH)"
fi

mkdir -p "${HOME}/.dsh/skills-manager"
if [[ ! -f "${HOME}/.dsh/skills-manager/state.json" || "${FORCE}" -eq 1 ]]; then
  cp "${SCRIPT_DIR}/skills-manager-state.json" "${HOME}/.dsh/skills-manager/state.json"
  chmod 644 "${HOME}/.dsh/skills-manager/state.json"
  echo "[OK] Seeded mutable starter ${HOME}/.dsh/skills-manager/state.json"
fi
