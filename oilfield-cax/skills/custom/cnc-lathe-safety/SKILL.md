---
name: cnc-lathe-safety
description: "Generate strictly controlled CNC lathe G-code drafts (G71/G70/G75/G76 canned cycles) and run LinuxCNC pure-simulation syntax/backplot checks. Use whenever asked for turning toolpaths, lathe G-code, or CNC machining programs."
---

# CNC Lathe G-Code Safety Redlines

CNC G-code is safety-critical. AI output is **STRICTLY A DRAFT** for human process-engineer review and simulation verification—never production-ready code for direct machine execution.

## Hard Safety Redlines (Non-Negotiable)

1. **Mandatory Draft Marking**: Every generated G-code file and response MUST start with the explicit draft warning header stating it is unverified AI draft code, requires process-engineer review, tool-offset/chuck-jaw collision check, and dry-run verification.
2. **Canned Cycles Only**: Restrict turning generation to standard, auditable Fanuc/ISO lathe canned cycles (`G71` rough turning, `G70` finish turning, `G75` grooving, `G76` threading) with explicit `G50` max spindle speed clamp, safe retract coordinates above stock OD, and coolant/spindle stop (`M09`, `M05`, `M30`).
3. **Deterministic Tooling Parameters**: Query `lookup_turning_tool` in `oilfield-cax` `kb/` for cutting speed ($V_c$), feed ($f$), and depth of cut ($a_p$) by workpiece material group; never guess aggressive feeds for nickel/stainless/alloy downhole steels.
4. **Mandatory Simulation Verification**: Generate drafts through `generate_lathe_gcode_draft` and validate with `oilfield-cax-linuxcnc-verify` (pure simulation syntax/motion/clearance checker). Report every warning or blocker verbatim.
5. **Absolute Prohibition**:
   - NEVER output commands or instructions that send G-code directly to a real CNC controller, serial/DNC link, or live machine tool.
   - NEVER bypass or tell the user they can skip process-engineer sign-off, chuck/tailstock interference checks, or single-block dry run.

## Output Checklist

- Workpiece stock dimensions (OD, bore, length, chuck clamping allowance) and coordinate zero (`G54` Z0 at finished front face).
- Tool list with nose radius compensation (`G41`/`G42` or compensated profile) and `G50` spindle speed limit.
- Complete draft G-code with warning header.
- Simulation verification result (`PASS`/`FAIL`, bounding-box check, rapid-move clearance check) and explicit sign-off reminder for the process engineer.
