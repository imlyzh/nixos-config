# Oilfield & Mechanical CAx Workspace (`AGENTS.md`)

This workstation runs an all-local, open-source mechanical & petroleum CAx toolchain managed declaratively on NixOS. Cloud LLM APIs assist reasoning, while all CAD models, drawings, FEA meshes/results, standards PDFs, and G-code drafts stay local.

## Non-Negotiable Engineering Guardrails

1. **Units**: Always work in **mm**, **MPa**, **°C**, and **kg** unless a cited standard explicitly requires dual units.
2. **B-Rep Master Only**: Parametric B-Rep `.step` (`build123d` or FreeCAD 1.0+) is the single source of engineering truth. Never use text-to-3D triangle meshes as master CAD models.
3. **Measure-Before-Report Gate**: Run `validate_tubular_geometry` (wall thickness, remaining wall at O-ring groove root, groove tolerances, mass, assembly clearance/interference) before reporting any CAD model finished.
4. **Standards Citation Order**: Consult `standards-lookup` — check local deterministic `kb/` tables first (`oilfield-cax` MCP), then local `qmd` standards library (`~/oilfield-cax/standards-md/`), then official registry status check (`std.samr.gov.cn`, `openstd.samr.gov.cn`, `hbba.sacinfo.org.cn`). Never invent clause numbers or allowable stresses from memory.
5. **FEA Verification**: Cross-check CalculiX/Code_Aster results against analytical Lamé / API 5C3 formulas and state safety factors explicitly (`pressure-fea-check`).
6. **CNC Lathe Safety**: Every lathe G-code output MUST follow `cnc-lathe-safety`, include the mandatory DRAFT warning header, pass simulation verification, and never be sent directly to a live CNC machine.

## Quick Skill Pointers

- New to the workflow or unsure which skill to use: invoke `/cax-guide`.
- Standards / allowable values / tolerances: `standards-lookup`.
- Tubular & lubricator 3D CAD / GB drawings: `oilfield-tubular-cad`.
- Collapse, buckling & hydrotest FEA: `pressure-fea-check`.
- Controlled CNC lathe drafts: `cnc-lathe-safety`.
