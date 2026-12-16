#!/usr/bin/env bash
set -euo pipefail

# User-space initializer for Oilfield CAx on NixOS.
# Note: DSH cordis.patch.yml, installed plugins, and cloud LLM API keys are managed by DSH itself
# (not pinned in NixOS). Use --seed-dsh-profile only once on a fresh profile if you want a starter seed.
#
# Usage:
#   oilfield-cax-init --workspace-only     # Create ~/oilfield-cax dirs & seed kb/*.yaml + AGENTS.md if missing
#   oilfield-cax-init --seed-dsh-profile   # One-time copy of sanitized DSH starter files (only if absent)
#   oilfield-cax-init --install-dsh        # Install @deepseek-ai/dsh (latest channel) into ~/oilfield-cax/npm-global
#   oilfield-cax-init --install-external   # Install qmd, build123d-mcp, mineru-mcp, mcp-calculix via npm/uv
#   oilfield-cax-init --all                # Workspace + --install-dsh + --install-external + --seed-dsh-profile

CAX_HOME="${OILFIELD_CAX_HOME:-${HOME}/oilfield-cax}"
BUNDLE_ROOT="${OILFIELD_CAX_BUNDLE_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
INSTALL_DSH=0
INSTALL_EXTERNAL=0
SEED_DSH_PROFILE=0
FORCE_PROFILE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --workspace-only) shift ;;
    --seed-dsh-profile) SEED_DSH_PROFILE=1; shift ;;
    --install-dsh) INSTALL_DSH=1; shift ;;
    --install-external) INSTALL_EXTERNAL=1; shift ;;
    --all) INSTALL_DSH=1; INSTALL_EXTERNAL=1; SEED_DSH_PROFILE=1; shift ;;
    --force-profile) SEED_DSH_PROFILE=1; FORCE_PROFILE=1; shift ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

mkdir -p \
  "${CAX_HOME}/workspace" \
  "${CAX_HOME}/standards-inbox" \
  "${CAX_HOME}/standards-md" \
  "${CAX_HOME}/qmd-index" \
  "${CAX_HOME}/kb" \
  "${CAX_HOME}/npm-global"

# Seed kb YAML tables if missing (writable copies; user edits are preserved)
for f in "${BUNDLE_ROOT}/oilfield-cax-mcp/kb/"*.yaml; do
  base="$(basename "$f")"
  if [[ ! -f "${CAX_HOME}/kb/${base}" ]]; then
    cp "$f" "${CAX_HOME}/kb/${base}"
    chmod 644 "${CAX_HOME}/kb/${base}"
    echo "[OK] Seeded ${CAX_HOME}/kb/${base}"
  fi
done

if [[ ! -f "${CAX_HOME}/AGENTS.md" ]]; then
  cp "${BUNDLE_ROOT}/dsh-profile/AGENTS.md" "${CAX_HOME}/AGENTS.md"
  chmod 644 "${CAX_HOME}/AGENTS.md"
  echo "[OK] Seeded ${CAX_HOME}/AGENTS.md"
fi

if [[ "${INSTALL_DSH}" -eq 1 ]]; then
  echo "[INFO] Installing @deepseek-ai/dsh@latest into ${CAX_HOME}/npm-global ..."
  npm install --prefix "${CAX_HOME}/npm-global" @deepseek-ai/dsh@latest
fi

if [[ "${INSTALL_EXTERNAL}" -eq 1 ]]; then
  echo "[INFO] Installing @tobilu/qmd into ${CAX_HOME}/npm-global ..."
  npm install --prefix "${CAX_HOME}/npm-global" @tobilu/qmd

  if command -v uv >/dev/null 2>&1; then
    echo "[INFO] Creating build123d-mcp venv (Python 3.12)..."
    uv venv --python 3.12 "${CAX_HOME}/.venv-build123d"
    uv pip install --python "${CAX_HOME}/.venv-build123d/bin/python" build123d git+https://github.com/pzfreo/build123d-mcp.git || \
      echo "[WARN] build123d-mcp install failed (check network/GitHub access)"

    echo "[INFO] Creating mineru-mcp venv (Python 3.12)..."
    uv venv --python 3.12 "${CAX_HOME}/.venv-mineru"
    uv pip install --python "${CAX_HOME}/.venv-mineru/bin/python" mineru-mcp || \
      echo "[WARN] mineru-mcp install failed (check network/PyPI access)"

    echo "[INFO] Creating mcp-calculix venv (Python 3.12)..."
    uv venv --python 3.12 "${CAX_HOME}/.venv-calculix"
    uv pip install --python "${CAX_HOME}/.venv-calculix/bin/python" git+https://github.com/superWorldSavior/mcp-calculix.git || \
      echo "[WARN] mcp-calculix install failed (check network/GitHub access)"
  else
    echo "[WARN] uv not found in PATH; skipping Python external MCP venvs."
  fi
fi

if [[ "${SEED_DSH_PROFILE}" -eq 1 ]]; then
  RENDER_ARGS=(--cax-home "${CAX_HOME}")
  if [[ "${FORCE_PROFILE}" -eq 1 ]]; then RENDER_ARGS+=(--force); fi
  bash "${BUNDLE_ROOT}/dsh-profile/render-profile.sh" "${RENDER_ARGS[@]}"
fi

echo "[DONE] Oilfield CAx workspace ready at ${CAX_HOME}."
echo "       打开 DeepSeek Harness 后，请在 DSH 设置页中填写您的云端 LLM API Key 并管理插件。"
