#!/usr/bin/env bash
set -euo pipefail

# Sync curated Tier-1 (15) + Tier-2 (13) skills from ~/.agents/skills
# and learning-coach from ~/.dsh/skills into this portable bundle.
# Explicitly excludes: cnki, dispatch, continue, .system/*, and pure SWE/FV skills.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENTS_SRC="${1:-${HOME}/.agents/skills}"
DSH_SRC="${2:-${HOME}/.dsh/skills}"
DEST_AGENTS="${SCRIPT_DIR}/migrated/agents"
DEST_DSH="${SCRIPT_DIR}/migrated/dsh"

TIER1=(
  reframe sharpen in-your-own-words grill-me grilling to-questionnaire
  deep-research research show-me bro diagnosing-bugs technical-writing
  unslop handoff wizard
)

TIER2=(
  swarm arena interrogate writing-for-agents correct retro domain-modeling
  grill-with-docs socratic-tutor wait-what i-have-adhd find-skills
  benchmark-checklist
)

DSH_KEEP=(
  learning-coach
)

mkdir -p "${DEST_AGENTS}" "${DEST_DSH}"

for skill in "${TIER1[@]}" "${TIER2[@]}"; do
  src="${AGENTS_SRC}/${skill}"
  if [[ ! -f "${src}/SKILL.md" ]]; then
    echo "[ERROR] Missing skill: ${src}/SKILL.md" >&2
    exit 1
  fi
  rm -rf "${DEST_AGENTS}/${skill}"
  cp -RL "${src}" "${DEST_AGENTS}/${skill}"
done

for skill in "${DSH_KEEP[@]}"; do
  src="${DSH_SRC}/${skill}"
  if [[ ! -f "${src}/SKILL.md" ]]; then
    echo "[ERROR] Missing DSH skill: ${src}/SKILL.md" >&2
    exit 1
  fi
  rm -rf "${DEST_DSH}/${skill}"
  cp -RL "${src}" "${DEST_DSH}/${skill}"
done

# Guard against forbidden temporary/personal skills
for forbidden in cnki dispatch continue; do
  rm -rf "${DEST_AGENTS}/${forbidden}" "${DEST_DSH}/${forbidden}"
done

echo "[OK] Synced $((${#TIER1[@]} + ${#TIER2[@]})) agents skills + ${#DSH_KEEP[@]} DSH skill into ${SCRIPT_DIR}/migrated/"
