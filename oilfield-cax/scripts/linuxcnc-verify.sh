#!/usr/bin/env bash
set -euo pipefail

# Pure-simulation CNC lathe G-code syntax & safety verifier.
# NEVER connects to a live machine or realtime controller.

if [[ $# -lt 1 ]]; then
  echo "Usage: oilfield-cax-linuxcnc-verify <draft.nc>" >&2
  exit 2
fi

NC_FILE="$1"
if [[ ! -f "${NC_FILE}" ]]; then
  echo "[FAIL] File not found: ${NC_FILE}" >&2
  exit 1
fi

# 1. Mandatory draft header and safety-code checks (always runs locally)
if ! head -n 6 "${NC_FILE}" | grep -q "DRAFT ONLY"; then
  echo "[FAIL] Missing mandatory DRAFT ONLY warning header in ${NC_FILE}" >&2
  exit 1
fi
if ! grep -q "G50" "${NC_FILE}"; then
  echo "[FAIL] Missing G50 spindle speed clamp in ${NC_FILE}" >&2
  exit 1
fi
if ! grep -qE "M30|M02" "${NC_FILE}"; then
  echo "[FAIL] Missing program end M30/M02 in ${NC_FILE}" >&2
  exit 1
fi

# 2. Optional LinuxCNC RS274NGC pure-simulation container check when image is configured
LCNC_IMAGE="${OILFIELD_LINUXCNC_SIM_IMAGE:-}"
if [[ -n "${LCNC_IMAGE}" ]] && command -v podman >/dev/null 2>&1; then
  ABS_DIR="$(cd "$(dirname "${NC_FILE}")" && pwd)"
  BASE_NAME="$(basename "${NC_FILE}")"
  podman run --rm -v "${ABS_DIR}:/work:ro,Z" "${LCNC_IMAGE}" rs274 -g "/work/${BASE_NAME}" >/dev/null
  echo "[PASS] Static safety + LinuxCNC RS274NGC pure-simulation check passed for ${NC_FILE} (DRAFT ONLY)"
else
  echo "[PASS] Static safety checks passed for ${NC_FILE} (DRAFT ONLY; set OILFIELD_LINUXCNC_SIM_IMAGE for container RS274NGC backplot)"
fi
