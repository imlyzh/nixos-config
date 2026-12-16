#!/usr/bin/env bash
set -euo pipefail

# Containerized Salome-Meca / Code_Aster runner via Podman or Apptainer on NixOS.
# Avoids hardcoded distro paths on NixOS while keeping elastoplastic / nonlinear contact FEA local.

IMAGE="${OILFIELD_CODE_ASTER_IMAGE:-docker.io/simvia/code_aster:stable}"
WORKDIR="${PWD}"

if [[ $# -eq 0 ]]; then
  echo "Usage: oilfield-cax-code-aster <export_file_or_command...>"
  echo "Env:   OILFIELD_CODE_ASTER_IMAGE=${IMAGE}"
  exit 0
fi

if command -v podman >/dev/null 2>&1; then
  exec podman run --rm -it -v "${WORKDIR}:/work:Z" -w /work "${IMAGE}" "$@"
elif command -v apptainer >/dev/null 2>&1; then
  exec apptainer exec --bind "${WORKDIR}:/work" --pwd /work "docker://${IMAGE}" "$@"
else
  echo "[ERROR] Neither podman nor apptainer found in PATH." >&2
  exit 1
fi
