---
name: pressure-fea-check
description: "Run structural strength, external collapse/buckling, and hydrostatic pressure FEA checks for downhole tubular tools and oilfield lubricators. Use when evaluating collapse safety factor, internal/hydrotest pressure, high-temperature derating, CalculiX/Gmsh/Code_Aster runs, or ParaView stress/buckling reports."
---

# Pressure & Collapse FEA Verification

Deliver reproducible, unit-consistent analytical + finite-element strength checks for downhole tubulars (external collapse/buckling) and lubricators (internal working & hydrostatic test pressure).

## Required Workflow

1. **Verify material & load case via `standards-lookup` / `oilfield-cax` `kb/`**:
   - Call `lookup_material` at the actual operating temperature (`temp_c`) to get high-temperature derated yield strength $S_y(T)$ and allowable stress $[\sigma]$.
   - For lubricators, call `lookup_pressure_class` to confirm working pressure and hydrostatic shell test pressure (typically 1.5× working pressure per API 6A / SY/T 5127, or as specified by standard).
2. **Choose the right solver path**:
   - **Downhole tubular external pressure / collapse & buckling**: call `run_downhole_collapse_fea`. Captures Lamé thick-wall external pressure stress, API 5C3 collapse regimes (yield / plastic / transition / elastic), wall reduction at O-ring grooves, and generates a Gmsh + CalculiX (`ccx`) static + `*BUCKLE` deck.
   - **Lubricator internal working & hydrostatic test**: call `run_lubricator_pressure_fea`. Evaluates Lamé hoop/radial/axial/von Mises stress at both working and hydrotest pressures, generates CalculiX (`ccx`) deck, and emits a Code_Aster (`.comm`) template when elastoplastic analysis, nonlinear seal/thread contact, or ASME VIII-2 stress linearization along a through-wall path is required (run via `oilfield-cax-code-aster` container wrapper).
3. **Mesh, boundary conditions & convergence discipline**:
   - Always document element type (prefer 2nd-order `C3D10` / `C3D20R` or axisymmetric `CAX8R`), minimum elements through wall thickness (>= 3 quadratic elements across critical wall / groove root), boundary constraints (prevent rigid-body motion without over-constraining radial Poisson expansion), and load application faces.
   - Cross-check FEA peak membrane/hoop stress against the analytical Lamé solution on the cylindrical body before trusting stress concentrations at grooves or transitions.
4. **Post-processing & mandatory report format**:
   - When `.frd`/`.vtk` results exist, generate stress contour and buckling mode images via ParaView (`pvpython` headless or `paraview` MCP) and inspect them.
   - Every report MUST explicitly list:
     - **工况与标准依据**（内/外压 MPa、温度 °C、材料与折减依据）
     - **理论解析基准**（Lamé 应力 / API 5C3 挤毁压力）
     - **FEA 极值结果**（最大 von Mises 应力位置与数值、一阶屈曲特征值因子）
     - **安全系数与结论**（对比目标安全系数，明确给出 `PASS` / `FAIL` 与结构改进建议）
