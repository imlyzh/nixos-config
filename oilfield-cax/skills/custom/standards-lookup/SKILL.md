---
name: standards-lookup
description: "Look up domestic (GB/T, SY/T, JB/T, NB/T, Mechanical Design Handbook) and international (API, ASME, ISO, ASTM) engineering standards, material allowables, O-ring grooves, pressure classes, and tolerances. Use before citing any standard clause, allowable stress, pressure rating, or groove/tolerance dimension."
---

# Standards Lookup (Domestic & International)

Enforce verifiable, cited engineering data. Never fabricate standard numbers, revision years, clause numbers, or allowable stress values from memory.

## Mandatory 3-Tier Lookup Order

Execute tiers in order and stop once a verified primary value is obtained, except when current-edition validity must also be confirmed:

1. **Tier 1 — Deterministic local tables (`oilfield-cax` MCP `kb/`)**:
   - Call `lookup_material`, `lookup_oring_groove`, `lookup_pressure_class`, `lookup_turning_tool`, or `lookup_tolerance` (or `list_kb_tables`) first.
   - Prefer Tier 1 over RAG whenever a structured table exists to eliminate OCR row/column misreads.
   - If the returned record carries a `verification_note` flagging an illustrative/handbook baseline, surface that note verbatim to the user.
2. **Tier 2 — Local private standards library (`qmd` MCP / `~/oilfield-cax/standards-md/`)**:
   - Query the local `qmd` MCP using exact standard codes first (BM25) and engineering terms second (hybrid/rerank).
   - If the required standard PDF is not yet ingested, tell the user to drop the licensed PDF into `~/oilfield-cax/standards-inbox/` and run `oilfield-cax-ingest-standards`.
3. **Tier 3 — Online edition/status verification only (never copyrighted full-text scraping)**:
   - Verify whether a standard is active, superseded, or withdrawn and confirm its latest revision year via official registries (`std.samr.gov.cn`, `openstd.samr.gov.cn`, `hbba.sacinfo.org.cn`, `api.org`, `asme.org`, `iso.org`) using `modsearch` or Playwright MCP.
   - Do not treat unverified blog snippets or forum tables as authoritative engineering allowables.

## Citation & Non-Fabrication Rules

- Every numeric value reported to the user MUST include: **标准号 + 年代号 + 表号/条款号** (e.g., `GB/T 3452.3-2005 表 2`, `API Spec 6A 21st Ed. Table 2`).
- When a value is missing from both Tier 1 (`kb/`) and Tier 2 (`qmd`), explicitly state **“未在本地标准库中检出该条款/许用值”**, name the exact standard/table needed, and ask the user to supply the licensed PDF or confirmed engineering value.
- Never silently mix units or extrapolate high-temperature material derating beyond the cited temperature range without flagging it as an unverified assumption.
