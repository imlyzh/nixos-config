#!/usr/bin/env bash
set -euo pipefail

# Ingest licensed domestic/international standards PDFs from ~/oilfield-cax/standards-inbox/
# Step 1: Parse PDF -> Markdown via MinerU (preferred for tables/formulas) or pdftotext fallback.
# Step 2: Refresh local QMD BM25 + semantic index (zero Docker, 100% local).

CAX_HOME="${OILFIELD_CAX_HOME:-${HOME}/oilfield-cax}"
INBOX="${CAX_HOME}/standards-inbox"
OUT_MD="${CAX_HOME}/standards-md"
QMD_INDEX="${CAX_HOME}/qmd-index"

mkdir -p "${INBOX}" "${OUT_MD}" "${QMD_INDEX}"

shopt -s nullglob
PDFS=("${INBOX}"/*.pdf "${INBOX}"/*.PDF)
if [[ ${#PDFS[@]} -eq 0 ]]; then
  echo "[INFO] ${INBOX} 中暂无 PDF 文件。请先放入标准 PDF 后重试。"
  exit 0
fi

MINERU_BIN="${CAX_HOME}/.venv-mineru/bin/mineru"
if [[ ! -x "${MINERU_BIN}" ]]; then
  MINERU_BIN="$(command -v mineru || true)"
fi

for pdf in "${PDFS[@]}"; do
  base="$(basename "${pdf%.*}")"
  target_dir="${OUT_MD}/${base}"
  mkdir -p "${target_dir}"
  if [[ -n "${MINERU_BIN}" && -x "${MINERU_BIN}" ]]; then
    echo "[INFO] Parsing ${pdf} via MinerU -> ${target_dir}"
    "${MINERU_BIN}" -p "${pdf}" -o "${target_dir}" || {
      echo "[WARN] MinerU failed on ${pdf}, falling back to pdftotext"
      pdftotext -layout "${pdf}" "${target_dir}/${base}.md"
    }
  elif command -v pdftotext >/dev/null 2>&1; then
    echo "[INFO] Parsing ${pdf} via pdftotext -> ${target_dir}/${base}.md"
    {
      echo "# ${base}"
      echo ""
      echo "> Source PDF: ${pdf}"
      echo ""
      pdftotext -layout "${pdf}" -
    } > "${target_dir}/${base}.md"
  else
    echo "[ERROR] Neither mineru nor pdftotext is available." >&2
    exit 1
  fi
done

QMD_BIN="$(command -v qmd || echo "${CAX_HOME}/npm-global/bin/qmd")"
if [[ -x "${QMD_BIN}" ]]; then
  echo "[INFO] Updating local QMD index for ${OUT_MD}..."
  QMD_INDEX_PATH="${QMD_INDEX}" "${QMD_BIN}" collection add "${OUT_MD}" --name oilfield-standards 2>/dev/null || true
  QMD_INDEX_PATH="${QMD_INDEX}" "${QMD_BIN}" update || true
  echo "[OK] QMD local standards index refreshed."
else
  echo "[WARN] qmd not installed yet. Run: oilfield-cax-init --install-external"
fi
