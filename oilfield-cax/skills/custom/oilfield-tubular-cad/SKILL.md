---
name: oilfield-tubular-cad
description: "Design parametric 3D B-Rep models and GB/T 2D drawings for downhole tubular housings, sensor barrels, subs, and lubricators. Use when creating or modifying mechanical/oilfield CAD parts, O-ring seal grooves, STEP/GLB exports, or FreeCAD/ezdxf GB engineering drawings."
---

# Oilfield Tubular CAD & GB Drawing Workflow

Produce manufacture-ready parametric B-Rep models (`.step`) and GB/T engineering drawings (`.dxf`). Never use text-to-3D triangle meshes as engineering master models.

## Required Workflow

1. **Lock units & inputs**:
   - All dimensions MUST be in **millimeters (mm)**; pressures in **MPa**; temperatures in **°C**.
   - Confirm OD, ID, total length, end connections, seal type (radial/axial O-ring), working pressure/temperature, and mating clearances before coding geometry.
2. **Consult `standards-lookup` / `oilfield-cax` `kb/` first**:
   - Call `lookup_material` for density and yield strength at operating temperature.
   - Call `lookup_oring_groove` for O-ring wire diameter, groove depth, groove width, corner radius, and squeeze/fill limits.
   - Call `lookup_tolerance` for mating shaft/bore fits.
3. **Build parametric B-Rep geometry**:
   - Author clean, parameterized Python scripts using `build123d` (preferred via `build123d` MCP or local Python) or FreeCAD 1.0+ Python API.
   - Export **`.step`** as the single source of engineering truth. Export **`.glb`** only as a secondary visualization asset for Blender/animation.
   - Preserve clear feature naming and parametric variables (`od_mm`, `id_mm`, `groove_depth_mm`, `groove_width_mm`, `fillet_r_mm`).
4. **Mandatory Measure-Before-Report Gate**:
   - Before declaring any model complete, call `validate_tubular_geometry` with the part parameters, O-ring groove specs, material, mating geometry (if an assembly), and exported `.step` path.
   - Verify all checks PASS: nominal wall thickness, **remaining wall thickness at O-ring groove root**, groove depth/width tolerances, O-ring radial compression and fill ratio, calculated mass, and zero unintended assembly interference.
   - If any check returns `FAIL`, revise the parametric model and re-run the gate before reporting.
5. **Export GB/T 2D Engineering Drawing (when requested)**:
   - Call `export_gb_drawing` to generate full-section / stepped-section / detail-view projections (FreeCAD TechDraw headless when `.step` is supplied) framed inside a GB/T 14689 & GB/T 10609.1 title block via `ezdxf`.
   - Report the generated `.step`, `.dxf`, key measured dimensions, and standard citations.
