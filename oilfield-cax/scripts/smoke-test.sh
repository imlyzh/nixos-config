#!/usr/bin/env bash
set -euo pipefail

# End-to-end smoke test for NixOS Oilfield CAx + DSH deliverable.

PASS=0
FAIL=0
WARN=0

check_cmd() {
  local label="$1" cmd="$2" required="${3:-1}"
  if command -v "${cmd}" >/dev/null 2>&1; then
    echo "[PASS] ${label}: $(command -v "${cmd}")"
    PASS=$((PASS + 1))
  elif [[ "${required}" -eq 1 ]]; then
    echo "[FAIL] ${label}: missing ${cmd}"
    FAIL=$((FAIL + 1))
  else
    echo "[WARN] ${label}: optional ${cmd} not installed yet"
    WARN=$((WARN + 1))
  fi
}

echo "=== 1. Core Open-Source CAx & Runtime Binaries ==="
check_cmd "FreeCAD CLI" freecadcmd 1
check_cmd "Gmsh" gmsh 1
check_cmd "CalculiX (ccx)" ccx 1
check_cmd "ParaView (pvpython)" pvpython 1
check_cmd "Blender" blender 1
check_cmd "LibreCAD" librecad 1
check_cmd "Chromium (Playwright)" chromium 1
check_cmd "Podman" podman 1
check_cmd "uv" uv 1
check_cmd "Node.js" node 1
check_cmd "pnpm" pnpm 1
check_cmd "pdftotext" pdftotext 1
check_cmd "oilfield-cax-mcp" oilfield-cax-mcp 1
check_cmd "QMD (optional npm)" qmd 0
check_cmd "DSH CLI (optional npm)" dsh 0

echo ""
echo "=== 2. Skills Inventory & Exclusion Guard ==="
for skill in cax-guide standards-lookup oilfield-tubular-cad pressure-fea-check cnc-lathe-safety reframe grill-me deep-research research technical-writing unslop handoff wizard swarm arena interrogate; do
  if [[ -f "${HOME}/.agents/skills/${skill}/SKILL.md" ]]; then
    PASS=$((PASS + 1))
  else
    echo "[FAIL] Missing skill: ~/.agents/skills/${skill}/SKILL.md"
    FAIL=$((FAIL + 1))
  fi
done
if [[ -f "${HOME}/.dsh/skills/learning-coach/SKILL.md" ]]; then
  echo "[PASS] learning-coach skill present"
  PASS=$((PASS + 1))
else
  echo "[FAIL] Missing ~/.dsh/skills/learning-coach/SKILL.md"
  FAIL=$((FAIL + 1))
fi
if [[ -e "${HOME}/.agents/skills/cnki" || -e "${HOME}/.dsh/skills/cnki" ]]; then
  echo "[FAIL] Forbidden skill cnki found!"
  FAIL=$((FAIL + 1))
else
  echo "[PASS] Forbidden skill cnki absent"
  PASS=$((PASS + 1))
fi
if [[ -f "${HOME}/.agents/pstack-models.md" ]] && grep -q "inherit-parent" "${HOME}/.agents/pstack-models.md"; then
  echo "[PASS] pstack-models.md configured with inherit-parent"
  PASS=$((PASS + 1))
else
  echo "[FAIL] ~/.agents/pstack-models.md missing or not set to inherit-parent"
  FAIL=$((FAIL + 1))
fi

echo ""
echo "=== 3. DSH Profile Sanitization Check ==="
CORDIS="${HOME}/.dsh/profiles/desktop/cordis.patch.yml"
if [[ -f "${CORDIS}" ]]; then
  if grep -qE "/Users/lyzh|sharedgpt|lwmicrosys|zohomcp|/Applications/Chromium|dsh-tavern|antigravity-acp" "${CORDIS}"; then
    echo "[FAIL] Unsanitized personal token/path leaked in ${CORDIS}"
    FAIL=$((FAIL + 1))
  else
    echo "[PASS] ${CORDIS} is sanitized (zero leaked personal paths/accounts)"
    PASS=$((PASS + 1))
  fi
else
  echo "[WARN] ${CORDIS} not initialized yet; run oilfield-cax-init --seed-dsh-profile or start DSH"
  WARN=$((WARN + 1))
fi

echo ""
echo "=== Summary: PASS=${PASS} WARN=${WARN} FAIL=${FAIL} ==="
[[ "${FAIL}" -eq 0 ]]
