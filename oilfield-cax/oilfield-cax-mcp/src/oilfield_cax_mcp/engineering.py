"""Core engineering calculators, FEA/CAD/DXF generators, and CNC lathe draft safety gates."""

from __future__ import annotations

import math
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any

import ezdxf

from . import kb

DRAFT_HEADER_LINES = [
    "(======================================================================)",
    "(DRAFT ONLY - AI GENERATED LATHE G-CODE - NOT VERIFIED FOR LIVE MACHINE)",
    "(严禁直接下发真机！必须经工艺员核对装夹/卡盘干涉/刀补并通过仿真校验与空运行)",
    "(======================================================================)",
]


def validate_tubular_geometry(
    od_mm: float,
    id_mm: float,
    length_mm: float,
    material_id: str = "42CrMo",
    min_allowed_wall_mm: float = 4.0,
    oring_wire_diameter_mm: float | None = None,
    groove_depth_mm: float | None = None,
    groove_width_mm: float | None = None,
    groove_application: str = "static_radial",
    has_backup_ring: bool = False,
    mating_bore_mm: float | None = None,
    mating_shaft_mm: float | None = None,
    step_path: str | None = None,
) -> dict[str, Any]:
    """Measure-before-report geometry validation gate for tubular oilfield parts (units: mm)."""
    checks: list[dict[str, Any]] = []
    issues: list[str] = []

    if od_mm <= 0 or id_mm < 0 or length_mm <= 0 or od_mm <= id_mm:
        return {
            "verdict": "FAIL",
            "issues": ["无效几何尺寸：必须满足 od_mm > id_mm >= 0 且 length_mm > 0（单位 mm）。"],
            "checks": [],
        }

    wall_nominal_mm = round((od_mm - id_mm) / 2.0, 4)
    nominal_ok = wall_nominal_mm >= min_allowed_wall_mm
    checks.append({
        "name": "nominal_wall_thickness",
        "measured_mm": wall_nominal_mm,
        "limit_min_mm": min_allowed_wall_mm,
        "status": "PASS" if nominal_ok else "FAIL",
    })
    if not nominal_ok:
        issues.append(f"名义壁厚 {wall_nominal_mm} mm 小于最小允许壁厚 {min_allowed_wall_mm} mm")

    mat = kb.lookup_material(material_id, temp_c=20.0)
    density = float(mat["density_kg_m3"]) if mat.get("found") else 7850.0
    volume_mm3 = math.pi / 4.0 * (od_mm**2 - id_mm**2) * length_mm
    mass_kg = round(volume_mm3 * 1e-9 * density, 4)

    groove_report: dict[str, Any] | None = None
    remaining_wall_mm = wall_nominal_mm
    if oring_wire_diameter_mm is not None and groove_depth_mm is not None and groove_width_mm is not None:
        remaining_wall_mm = round(wall_nominal_mm - groove_depth_mm, 4)
        rem_ok = remaining_wall_mm >= min_allowed_wall_mm
        checks.append({
            "name": "groove_root_remaining_wall",
            "measured_mm": remaining_wall_mm,
            "limit_min_mm": min_allowed_wall_mm,
            "status": "PASS" if rem_ok else "FAIL",
        })
        if not rem_ok:
            issues.append(f"O型圈槽底剩余壁厚 {remaining_wall_mm} mm 小于最小允许壁厚 {min_allowed_wall_mm} mm")

        std = kb.lookup_oring_groove(oring_wire_diameter_mm, groove_application)
        compression = round((oring_wire_diameter_mm - groove_depth_mm) / oring_wire_diameter_mm, 4)
        oring_area = math.pi * (oring_wire_diameter_mm**2) / 4.0
        groove_area = groove_depth_mm * groove_width_mm
        fill_ratio = round(oring_area / groove_area, 4) if groove_area > 0 else 9.99
        groove_report = {
            "wire_diameter_mm": oring_wire_diameter_mm,
            "groove_depth_mm": groove_depth_mm,
            "groove_width_mm": groove_width_mm,
            "compression_ratio": compression,
            "fill_ratio": fill_ratio,
            "standard_lookup_found": bool(std.get("found")),
            "citation": std.get("citation"),
        }
        if std.get("found"):
            d_min, d_max = float(std["groove_depth_min_mm"]), float(std["groove_depth_max_mm"])
            w_min = float(std['groove_width_one_backup_min_mm'] if has_backup_ring else std['groove_width_no_backup_min_mm'])
            w_max = float(std['groove_width_one_backup_max_mm'] if has_backup_ring else std['groove_width_no_backup_max_mm'])
            c_min, c_max = float(std["compression_ratio_min"]), float(std["compression_ratio_max"])
            f_max = float(std["max_fill_ratio"])

            depth_ok = d_min <= groove_depth_mm <= d_max
            width_ok = w_min <= groove_width_mm <= w_max
            comp_ok = c_min <= compression <= c_max
            fill_ok = fill_ratio <= f_max
            checks.extend([
                {"name": "oring_groove_depth", "measured_mm": groove_depth_mm, "range_mm": [d_min, d_max], "status": "PASS" if depth_ok else "FAIL"},
                {"name": "oring_groove_width", "measured_mm": groove_width_mm, "range_mm": [w_min, w_max], "status": "PASS" if width_ok else "FAIL"},
                {"name": "oring_compression_ratio", "measured": compression, "range": [c_min, c_max], "status": "PASS" if comp_ok else "FAIL"},
                {"name": "oring_fill_ratio", "measured": fill_ratio, "limit_max": f_max, "status": "PASS" if fill_ok else "FAIL"},
            ])
            cite = std.get("citation", "")
            if not depth_ok:
                issues.append(f"O型圈槽深 {groove_depth_mm} mm 超出标准范围 [{d_min}, {d_max}] mm ({cite})")
            if not width_ok:
                issues.append(f"O型圈槽宽 {groove_width_mm} mm 超出标准范围 [{w_min}, {w_max}] mm ({cite})")
            if not comp_ok:
                issues.append(f"O型圈压缩率 {compression:.1%} 超出推荐范围 [{c_min:.0%}, {c_max:.0%}]")
            if not fill_ok:
                issues.append(f"O型圈槽填充率 {fill_ratio:.1%} 超过上限 {f_max:.0%}")

    if mating_bore_mm is not None:
        diametral_clearance = round(mating_bore_mm - od_mm, 4)
        ok = diametral_clearance >= 0.0
        checks.append({
            "name": "od_to_mating_bore_clearance",
            "measured_mm": diametral_clearance,
            "status": "PASS" if ok else "FAIL",
        })
        if not ok:
            issues.append(f"装配干涉：外径 {od_mm} mm 大于配合孔径 {mating_bore_mm} mm（干涉量 {-diametral_clearance} mm）")

    if mating_shaft_mm is not None:
        diametral_clearance = round(id_mm - mating_shaft_mm, 4)
        ok = diametral_clearance >= 0.0
        checks.append({
            "name": "id_to_mating_shaft_clearance",
            "measured_mm": diametral_clearance,
            "status": "PASS" if ok else "FAIL",
        })
        if not ok:
            issues.append(f"装配干涉：内径 {id_mm} mm 小于配合轴径 {mating_shaft_mm} mm（干涉量 {-diametral_clearance} mm）")

    step_info: dict[str, Any] | None = None
    if step_path:
        p = Path(step_path).expanduser()
        exists = p.is_file() and p.stat().st_size > 0
        step_info = {"path": str(p), "exists": exists, "size_bytes": p.stat().st_size if exists else 0}
        checks.append({"name": "step_master_file_present", "path": str(p), "status": "PASS" if exists else "FAIL"})
        if not exists:
            issues.append(f"未找到有效的 STEP 主模型文件：{p}")

    verdict = "PASS" if not issues else "FAIL"
    return {
        "verdict": verdict,
        "units": "mm / kg",
        "od_mm": od_mm,
        "id_mm": id_mm,
        "length_mm": length_mm,
        "nominal_wall_mm": wall_nominal_mm,
        "groove_root_remaining_wall_mm": remaining_wall_mm,
        "estimated_mass_kg": mass_kg,
        "material": {"id": material_id, "citation": mat.get("citation"), "density_kg_m3": density},
        "oring_groove": groove_report,
        "step_file": step_info,
        "checks": checks,
        "issues": issues,
    }


def run_downhole_collapse_fea(
    od_mm: float,
    id_mm: float,
    length_mm: float,
    external_pressure_mpa: float,
    temp_c: float = 150.0,
    material_id: str = "42CrMo",
    groove_depth_mm: float = 0.0,
    required_safety_factor: float = 1.5,
    work_dir: str | None = None,
    execute: bool = False,
) -> dict[str, Any]:
    """Analytical Lame + API 5C3 elastic/yield external collapse check and Gmsh/CalculiX deck generator."""
    mat = kb.lookup_material(material_id, temp_c=temp_c)
    if not mat.get("found"):
        return {"status": "ERROR", "message": mat["message"], "available_materials": mat.get("available_materials")}

    ro = od_mm / 2.0
    ri = id_mm / 2.0
    t_nom = ro - ri
    t_eff = t_nom - groove_depth_mm
    if t_eff <= 0 or external_pressure_mpa <= 0:
        return {"status": "ERROR", "message": "无效壁厚或外压输入。"}

    ro_eff = ri + t_eff
    sy_t = float(mat["yield_strength_at_temp_mpa"])
    E = float(mat["youngs_modulus_mpa"])
    nu = float(mat["poissons_ratio"])
    mat_name = str(mat["material_id"])
    mat_cite = str(mat["citation"])

    lame_hoop_id_mpa = round(2.0 * external_pressure_mpa * (ro_eff**2) / (ro_eff**2 - ri**2), 2)
    p_yield_collapse_mpa = round(sy_t * (ro_eff**2 - ri**2) / (2.0 * (ro_eff**2)), 2)
    d_eff = 2.0 * ro_eff
    p_elastic_collapse_mpa = round((2.0 * E / (1.0 - nu**2)) * ((t_eff / d_eff) ** 3), 2)
    p_governing_mpa = min(p_yield_collapse_mpa, p_elastic_collapse_mpa)
    governing_mode = "yield_collapse" if p_yield_collapse_mpa <= p_elastic_collapse_mpa else "elastic_buckling"
    safety_factor = round(p_governing_mpa / external_pressure_mpa, 3)
    verdict = "PASS" if safety_factor >= required_safety_factor else "FAIL"

    generated_files: dict[str, str] = {}
    solver_run: dict[str, Any] = {"executed": False, "reason": "execute=False (analytical + deck generated)"}

    if work_dir:
        wdir = Path(work_dir).expanduser()
        wdir.mkdir(parents=True, exist_ok=True)
        geo_path = wdir / "downhole_collapse.geo"
        inp_path = wdir / "downhole_collapse.inp"

        geo_content = (
            "// Axisymmetric downhole tubular collapse model (mm)\n"
            'SetFactory("OpenCASCADE");\n'
            f"ri = {ri:.4f}; ro = {ro_eff:.4f}; L = {length_mm:.4f};\n"
            "Rectangle(1) = {ri, 0, 0, ro - ri, L};\n"
            'Physical Surface("BODY") = {1};\n'
            f"Mesh.CharacteristicLengthMax = {max(t_eff / 4.0, 1.0):.3f};\n"
            "Mesh.ElementOrder = 2;\n"
        )
        geo_path.write_text(geo_content, encoding="utf-8")

        inp_content = (
            "** CalculiX (ccx) downhole external collapse template (units: mm, MPa, N)\n"
            f"** Material: {mat_name} @ {temp_c} C | Citation: {mat_cite}\n"
            f"** External pressure: {external_pressure_mpa} MPa | Effective wall: {t_eff:.3f} mm\n"
            "*INCLUDE, INPUT=mesh.msh.inp\n"
            f"*MATERIAL, NAME={mat_name}\n"
            f"*ELASTIC\n{E:.1f}, {nu:.3f}\n"
            f"*SOLID SECTION, ELSET=EALL, MATERIAL={mat_name}\n"
            "*BOUNDARY\nN_Z0, 3, 3, 0.0\n"
            f"*STEP\n*STATIC\n*DLOAD\nE_OUTER, P3, {external_pressure_mpa:.3f}\n"
            "*NODE FILE\nU\n*EL FILE\nS\n*END STEP\n"
            f"*STEP\n*BUCKLE\n5\n*DLOAD\nE_OUTER, P3, {external_pressure_mpa:.3f}\n"
            "*NODE FILE\nU\n*END STEP\n"
        )
        inp_path.write_text(inp_content, encoding="utf-8")
        generated_files = {"gmsh_geo": str(geo_path), "calculix_inp": str(inp_path)}

        if execute:
            gmsh_bin = shutil.which("gmsh")
            ccx_bin = shutil.which("ccx")
            if gmsh_bin and ccx_bin:
                proc = subprocess.run(
                    [gmsh_bin, "-2", str(geo_path), "-o", str(wdir / "downhole_collapse.msh")],
                    capture_output=True,
                    text=True,
                    check=False,
                )
                solver_run = {
                    "executed": True,
                    "gmsh_bin": gmsh_bin,
                    "ccx_bin": ccx_bin,
                    "gmsh_exit_code": proc.returncode,
                    "note": "Gmsh 网格已生成；导出 CalculiX 表面集(E_OUTER/N_Z0)后可直接执行 ccx -i downhole_collapse。",
                }
            else:
                solver_run = {
                    "executed": False,
                    "reason": f"未在 PATH 找到完整求解器 (gmsh={gmsh_bin}, ccx={ccx_bin})",
                }

    return {
        "verdict": verdict,
        "load_case": "downhole_external_collapse",
        "inputs": {
            "od_mm": od_mm,
            "id_mm": id_mm,
            "effective_wall_mm": round(t_eff, 4),
            "groove_depth_mm": groove_depth_mm,
            "length_mm": length_mm,
            "external_pressure_mpa": external_pressure_mpa,
            "temp_c": temp_c,
            "required_safety_factor": required_safety_factor,
        },
        "material": {
            "material_id": mat_name,
            "yield_strength_at_temp_mpa": sy_t,
            "yield_derating_factor": mat["yield_derating_factor"],
            "citation": mat_cite,
            "verification_note": mat["verification_note"],
        },
        "analytical_results": {
            "lame_peak_hoop_stress_id_mpa": lame_hoop_id_mpa,
            "yield_collapse_pressure_mpa": p_yield_collapse_mpa,
            "elastic_buckling_pressure_mpa": p_elastic_collapse_mpa,
            "governing_collapse_pressure_mpa": p_governing_mpa,
            "governing_mode": governing_mode,
            "safety_factor": safety_factor,
        },
        "generated_files": generated_files,
        "solver_run": solver_run,
    }


def run_lubricator_pressure_fea(
    od_mm: float,
    id_mm: float,
    length_mm: float,
    pressure_class: str = "70MPa_10K",
    working_pressure_mpa: float | None = None,
    hydrotest_pressure_mpa: float | None = None,
    temp_c: float = 100.0,
    material_id: str = "35CrMo",
    work_dir: str | None = None,
    emit_code_aster_template: bool = True,
) -> dict[str, Any]:
    """Analytical Lame internal working & hydrostatic test check + CalculiX/Code_Aster template generator."""
    mat = kb.lookup_material(material_id, temp_c=temp_c)
    if not mat.get("found"):
        return {"status": "ERROR", "message": mat["message"], "available_materials": mat.get("available_materials")}

    pclass = kb.lookup_pressure_class(pressure_class)
    if working_pressure_mpa is None:
        if not pclass.get("found"):
            return {"status": "ERROR", "message": pclass["message"]}
        working_pressure_mpa = float(pclass["working_pressure_mpa"])
    if hydrotest_pressure_mpa is None:
        hydrotest_pressure_mpa = float(pclass["hydrostatic_test_pressure_mpa"]) if pclass.get("found") else round(working_pressure_mpa * 1.5, 2)

    min_sf_work = float(pclass["min_yield_safety_factor_working"]) if pclass.get("found") else 2.0
    min_sf_test = float(pclass["min_yield_safety_factor_hydrotest"]) if pclass.get("found") else 1.2

    ro = od_mm / 2.0
    ri = id_mm / 2.0
    if ro <= ri or ri <= 0:
        return {"status": "ERROR", "message": "无效几何尺寸：必须满足 od_mm > id_mm > 0"}

    sy_t = float(mat["yield_strength_at_temp_mpa"])
    sy_20 = float(mat["yield_strength_20c_mpa"])
    E = float(mat["youngs_modulus_mpa"])
    nu = float(mat["poissons_ratio"])
    mat_name = str(mat["material_id"])

    def _lame_internal(p_mpa: float, sy_ref: float) -> dict[str, float]:
        k2 = (ro / ri) ** 2
        s_hoop = p_mpa * (k2 + 1.0) / (k2 - 1.0)
        s_rad = -p_mpa
        s_axial = p_mpa / (k2 - 1.0)
        s_vm = math.sqrt(0.5 * ((s_hoop - s_rad) ** 2 + (s_rad - s_axial) ** 2 + (s_axial - s_hoop) ** 2))
        return {
            "pressure_mpa": p_mpa,
            "hoop_stress_id_mpa": round(s_hoop, 2),
            "radial_stress_id_mpa": round(s_rad, 2),
            "axial_stress_mpa": round(s_axial, 2),
            "von_mises_id_mpa": round(s_vm, 2),
            "yield_safety_factor": round(sy_ref / s_vm, 3) if s_vm > 0 else 999.0,
        }

    work_res = _lame_internal(working_pressure_mpa, sy_t)
    test_res = _lame_internal(hydrotest_pressure_mpa, sy_20)
    work_ok = work_res["yield_safety_factor"] >= min_sf_work
    test_ok = test_res["yield_safety_factor"] >= min_sf_test
    verdict = "PASS" if (work_ok and test_ok) else "FAIL"

    generated_files: dict[str, str] = {}
    if work_dir:
        wdir = Path(work_dir).expanduser()
        wdir.mkdir(parents=True, exist_ok=True)
        inp_path = wdir / "lubricator_hydrotest.inp"
        inp_content = (
            "** CalculiX (ccx) lubricator internal/hydrotest pressure template (mm, MPa, N)\n"
            f"** Material: {mat_name} | Working: {working_pressure_mpa} MPa @ {temp_c} C | Hydrotest: {hydrotest_pressure_mpa} MPa @ 20 C\n"
            "*INCLUDE, INPUT=mesh.msh.inp\n"
            f"*MATERIAL, NAME={mat_name}\n*ELASTIC\n{E:.1f}, {nu:.3f}\n"
            f"*SOLID SECTION, ELSET=EALL, MATERIAL={mat_name}\n"
            "*BOUNDARY\nN_BASE, 3, 3, 0.0\n"
            f"*STEP\n*STATIC\n*DLOAD\nE_INNER, P1, {hydrotest_pressure_mpa:.3f}\n"
            "*NODE FILE\nU\n*EL FILE\nS\n*END STEP\n"
        )
        inp_path.write_text(inp_content, encoding="utf-8")
        generated_files["calculix_inp"] = str(inp_path)

        if emit_code_aster_template:
            comm_path = wdir / "lubricator_code_aster.comm"
            comm_content = (
                "# Code_Aster (Salome-Meca container) elastoplastic & stress-linearization template\n"
                "# Run via: oilfield-cax-code-aster lubricator_code_aster.export\n"
                "DEBUT()\n"
                "MESH = LIRE_MAILLAGE(FORMAT='MED')\n"
                "MODEL = AFFE_MODELE(MAILLAGE=MESH, AFFE=_F(TOUT='OUI', PHENOMENE='MECANIQUE', MODELISATION='AXIS'))\n"
                f"MAT = DEFI_MATERIAU(ELAS=_F(E={E:.1f}, NU={nu:.3f}), ECRO_LINE=_F(D_SIGM_EPSI=2000.0, SY={sy_20:.1f}))\n"
                "CHMAT = AFFE_MATERIAU(MAILLAGE=MESH, AFFE=_F(TOUT='OUI', MATER=MAT))\n"
                f"# Apply hydrotest internal pressure = {hydrotest_pressure_mpa:.2f} MPa on GROUP_MA=INNER_WALL\n"
                "# Extract ASME VIII-2 stress linearization with MACR_LIGN_COUPE + POST_RCCM / POST_RELEVE_T\n"
                "FIN()\n"
            )
            comm_path.write_text(comm_content, encoding="utf-8")
            generated_files["code_aster_comm"] = str(comm_path)

    return {
        "verdict": verdict,
        "load_case": "lubricator_internal_and_hydrotest",
        "pressure_class": {
            "name": pclass.get("pressure_class", pressure_class),
            "citation": pclass.get("citation"),
            "min_sf_working": min_sf_work,
            "min_sf_hydrotest": min_sf_test,
        },
        "material": {
            "material_id": mat_name,
            "yield_20c_mpa": sy_20,
            "yield_at_temp_mpa": sy_t,
            "temp_c": temp_c,
            "citation": mat["citation"],
        },
        "working_case": work_res,
        "hydrotest_case": test_res,
        "generated_files": generated_files,
    }


GB_SHEET_SIZES_MM: dict[str, tuple[float, float]] = {
    "A4": (297.0, 210.0),
    "A3": (420.0, 297.0),
    "A2": (594.0, 420.0),
    "A1": (841.0, 594.0),
}


def export_gb_drawing(
    output_dxf_path: str,
    part_name: str,
    drawing_number: str,
    od_mm: float,
    id_mm: float,
    length_mm: float,
    material_label: str = "42CrMo (GB/T 3077-2015)",
    sheet_size: str = "A3",
    scale_label: str = "1:2",
    designer: str = "liuchun",
    step_path: str | None = None,
) -> dict[str, Any]:
    """Generate a GB/T 14689 & GB/T 10609.1 framed DXF full-section drawing via ezdxf (+ optional FreeCAD TechDraw script)."""
    size_key = sheet_size.upper()
    if size_key not in GB_SHEET_SIZES_MM:
        return {"status": "ERROR", "message": f"不支持的图幅 {sheet_size}，可选：{list(GB_SHEET_SIZES_MM)}"}

    W, H = GB_SHEET_SIZES_MM[size_key]
    left_margin = 25.0
    other_margin = 5.0 if size_key == "A4" else 10.0

    out_path = Path(output_dxf_path).expanduser()
    out_path.parent.mkdir(parents=True, exist_ok=True)

    doc = ezdxf.new("R2010")
    msp = doc.modelspace()
    doc.layers.add("GB_BORDER", color=7)
    doc.layers.add("GB_TITLEBLOCK", color=7)
    doc.layers.add("PART_OUTLINE", color=3)
    doc.layers.add("CENTERLINE", color=1)
    doc.layers.add("HATCH_SECTION", color=8)
    doc.layers.add("ANNOTATIONS", color=2)

    msp.add_lwpolyline([(0, 0), (W, 0), (W, H), (0, H), (0, 0)], dxfattribs={"layer": "GB_BORDER"})
    x0, y0, x1, y1 = left_margin, other_margin, W - other_margin, H - other_margin
    msp.add_lwpolyline([(x0, y0), (x1, y0), (x1, y1), (x0, y1), (x0, y0)], dxfattribs={"layer": "GB_BORDER"})

    tb_w, tb_h = 180.0, 56.0
    tb_x0, tb_y0 = x1 - tb_w, y0
    msp.add_lwpolyline(
        [(tb_x0, tb_y0), (x1, tb_y0), (x1, tb_y0 + tb_h), (tb_x0, tb_y0 + tb_h), (tb_x0, tb_y0)],
        dxfattribs={"layer": "GB_TITLEBLOCK"},
    )
    for dy in (14.0, 28.0, 42.0):
        msp.add_line((tb_x0, tb_y0 + dy), (x1, tb_y0 + dy), dxfattribs={"layer": "GB_TITLEBLOCK"})
    for dx in (60.0, 120.0):
        msp.add_line((tb_x0 + dx, tb_y0), (tb_x0 + dx, tb_y0 + tb_h), dxfattribs={"layer": "GB_TITLEBLOCK"})

    msp.add_text(f"名称: {part_name}", dxfattribs={"height": 4.0, "layer": "ANNOTATIONS"}).set_placement((tb_x0 + 4, tb_y0 + 45))
    msp.add_text(f"图号: {drawing_number}", dxfattribs={"height": 3.5, "layer": "ANNOTATIONS"}).set_placement((tb_x0 + 64, tb_y0 + 45))
    msp.add_text(f"材料: {material_label}", dxfattribs={"height": 3.2, "layer": "ANNOTATIONS"}).set_placement((tb_x0 + 4, tb_y0 + 31))
    msp.add_text(f"比例: {scale_label} | 图幅: {size_key}", dxfattribs={"height": 3.2, "layer": "ANNOTATIONS"}).set_placement((tb_x0 + 64, tb_y0 + 31))
    msp.add_text(f"设计: {designer}", dxfattribs={"height": 3.2, "layer": "ANNOTATIONS"}).set_placement((tb_x0 + 4, tb_y0 + 17))
    msp.add_text("单位: mm | GB/T 14689 & 10609.1", dxfattribs={"height": 3.0, "layer": "ANNOTATIONS"}).set_placement((tb_x0 + 64, tb_y0 + 17))
    msp.add_text("第一角投影 | 未注公差 GB/T 1804-m", dxfattribs={"height": 3.0, "layer": "ANNOTATIONS"}).set_placement((tb_x0 + 4, tb_y0 + 4))

    avail_w = (x1 - x0) - 60.0
    avail_h = (y1 - (tb_y0 + tb_h)) - 30.0
    fit_scale = min(avail_w / max(length_mm, 1.0), avail_h / max(od_mm, 1.0), 1.0)
    draw_l = length_mm * fit_scale
    draw_ro = (od_mm / 2.0) * fit_scale
    draw_ri = (id_mm / 2.0) * fit_scale
    cx = x0 + (x1 - x0) / 2.0
    cy = (tb_y0 + tb_h) + (y1 - (tb_y0 + tb_h)) / 2.0
    lx0, lx1 = cx - draw_l / 2.0, cx + draw_l / 2.0

    upper_wall = [(lx0, cy + draw_ri), (lx1, cy + draw_ri), (lx1, cy + draw_ro), (lx0, cy + draw_ro), (lx0, cy + draw_ri)]
    lower_wall = [(lx0, cy - draw_ro), (lx1, cy - draw_ro), (lx1, cy - draw_ri), (lx0, cy - draw_ri), (lx0, cy - draw_ro)]
    msp.add_lwpolyline(upper_wall, dxfattribs={"layer": "PART_OUTLINE"})
    msp.add_lwpolyline(lower_wall, dxfattribs={"layer": "PART_OUTLINE"})
    msp.add_line((lx0, cy - draw_ri), (lx0, cy + draw_ri), dxfattribs={"layer": "PART_OUTLINE"})
    msp.add_line((lx1, cy - draw_ri), (lx1, cy + draw_ri), dxfattribs={"layer": "PART_OUTLINE"})
    msp.add_line((lx0 - 10, cy), (lx1 + 10, cy), dxfattribs={"layer": "CENTERLINE"})
    for poly in (upper_wall[:-1], lower_wall[:-1]):
        hatch = msp.add_hatch(color=8, dxfattribs={"layer": "HATCH_SECTION"})
        hatch.set_pattern_fill("ANSI31", scale=1.0)
        hatch.paths.add_polyline_path(poly, is_closed=True)

    msp.add_text(
        f"A-A 全剖视图 | OD={od_mm:.2f} mm, ID={id_mm:.2f} mm, L={length_mm:.2f} mm",
        dxfattribs={"height": 3.8, "layer": "ANNOTATIONS"},
    ).set_placement((lx0, cy + draw_ro + 8.0))

    doc.saveas(str(out_path))

    freecad_script_path = None
    if step_path:
        fc_script = out_path.with_suffix(".freecad_techdraw.py")
        fc_content = (
            "# Headless FreeCAD 1.0+ TechDraw projection helper\n"
            f"# Run via: freecadcmd {fc_script.name}\n"
            "import FreeCAD, Part, TechDraw\n"
            "doc = FreeCAD.newDocument('GBDrawing')\n"
            f"shape = Part.read({step_path!r})\n"
            "obj = doc.addObject('Part::Feature', 'MasterModel')\n"
            "obj.Shape = shape\n"
            "doc.recompute()\n"
            "print('Loaded STEP bounding box:', shape.BoundBox)\n"
        )
        fc_script.write_text(fc_content, encoding="utf-8")
        freecad_script_path = str(fc_script)

    return {
        "status": "OK",
        "dxf_path": str(out_path),
        "sheet_size": size_key,
        "standard_citations": ["GB/T 14689-2008 图纸幅面和格式", "GB/T 10609.1-2008 标题栏"],
        "freecad_helper_script": freecad_script_path,
        "freecadcmd_available": bool(shutil.which("freecadcmd")),
    }


def validate_lathe_gcode_safety(gcode_text: str, stock_od_mm: float) -> dict[str, Any]:
    """Static safety & syntax checks on lathe G-code drafts before LinuxCNC simulation."""
    lines = [ln.strip() for ln in gcode_text.splitlines() if ln.strip()]
    errors: list[str] = []
    warnings: list[str] = []

    if not any("DRAFT ONLY" in ln for ln in lines[:6]):
        errors.append("缺少强制草稿警告头 (DRAFT ONLY)")
    if not any("G50" in ln for ln in lines):
        errors.append("缺少 G50 最高主轴转速限制")
    if not any("M30" in ln or "M02" in ln for ln in lines):
        errors.append("缺少程序结束指令 M30/M02")

    for idx, ln in enumerate(lines, start=1):
        if ln.startswith("(") or ln.startswith("%"):
            continue
        if re.search(r"\bG0?0\b", ln):
            x_match = re.search(r"X(-?\d+(?:\.\d+)?)", ln)
            z_match = re.search(r"Z(-?\d+(?:\.\d+)?)", ln)
            if x_match and z_match:
                x_val = float(x_match.group(1))
                z_val = float(z_match.group(1))
                if x_val < stock_od_mm and z_val <= 0.0:
                    errors.append(f"第 {idx} 行存在快速定位撞刀风险: {ln} (X{x_val} < 毛坯外径 {stock_od_mm} 且 Z{z_val} <= 0)")

    return {"passed": len(errors) == 0, "errors": errors, "warnings": warnings}


def generate_lathe_gcode_draft(
    stock_od_mm: float,
    finish_od_mm: float,
    turn_length_mm: float,
    material_group: str = "alloy_steel",
    groove_z_mm: float | None = None,
    groove_root_od_mm: float | None = None,
    groove_width_mm: float | None = None,
    output_nc_path: str | None = None,
) -> dict[str, Any]:
    """Generate controlled Fanuc/ISO G71/G70/G75 lathe G-code draft with mandatory DRAFT header and safety checks."""
    if stock_od_mm <= finish_od_mm or finish_od_mm <= 0 or turn_length_mm <= 0:
        return {"status": "ERROR", "message": "无效车削尺寸：须满足 stock_od_mm > finish_od_mm > 0 且 turn_length_mm > 0"}

    rough = kb.lookup_turning_tool(material_group, "rough_od")
    finish = kb.lookup_turning_tool(material_group, "finish_od")
    groove_tool = kb.lookup_turning_tool(material_group, "groove")

    vc_r = int(rough["vc_m_min"]) if rough.get("found") else 100
    f_r = float(rough["feed_mm_rev"]) if rough.get("found") else 0.20
    doc_r = float(rough["doc_mm"]) if rough.get("found") else 1.5
    rpm_cap = int(rough["max_spindle_rpm"]) if rough.get("found") else 1200

    vc_f = int(finish["vc_m_min"]) if finish.get("found") else 140
    f_f = float(finish["feed_mm_rev"]) if finish.get("found") else 0.10

    safe_x = round(stock_od_mm + 6.0, 2)
    chamfer = 1.0
    lines = list(DRAFT_HEADER_LINES) + [
        "%",
        "O9001 (OILFIELD TUBULAR LATHE DRAFT - VERIFY BEFORE USE)",
        "G21 G18 G40 G99 (MM, XZ PLANE, CANCEL COMP, FEED/REV)",
        f"G50 S{rpm_cap} (SPINDLE SPEED CLAMP)",
        "T0101 (ROUGH OD INSERT)",
        f"G96 S{vc_r} M03 M08",
        f"G00 X{safe_x:.2f} Z2.00",
        f"G71 U{doc_r:.2f} R0.50",
        f"G71 P100 Q200 U0.40 W0.10 F{f_r:.2f}",
        f"N100 G00 X{finish_od_mm - 2.0 * chamfer:.2f}",
        "G01 Z0.00 F0.15",
        f"X{finish_od_mm:.2f} Z-{chamfer:.2f}",
        f"Z-{turn_length_mm:.2f}",
        f"N200 X{stock_od_mm + 2.0:.2f}",
        f"G00 X{safe_x:.2f} Z50.00",
        "T0202 (FINISH OD INSERT)",
        f"G96 S{vc_f} M03 M08",
        f"G00 X{safe_x:.2f} Z2.00",
        f"G70 P100 Q200 F{f_f:.2f}",
        f"G00 X{safe_x:.2f} Z50.00",
    ]

    if groove_z_mm is not None and groove_root_od_mm is not None and groove_width_mm is not None:
        vc_g = int(groove_tool["vc_m_min"]) if groove_tool.get("found") else 80
        f_g = float(groove_tool["feed_mm_rev"]) if groove_tool.get("found") else 0.08
        lines.extend([
            "T0303 (O-RING GROOVING TOOL - VERIFY WIDTH & CORNER R)",
            f"G96 S{vc_g} M03 M08",
            f"G00 X{safe_x:.2f} Z-{groove_z_mm:.2f}",
            "G75 R0.50",
            f"G75 X{groove_root_od_mm:.2f} Z-{groove_z_mm + groove_width_mm:.2f} P500 Q1000 F{f_g:.2f}",
            f"G00 X{safe_x:.2f}",
            "G00 Z50.00",
        ])

    lines.extend([
        "M09",
        "M05",
        "M30",
        "%",
    ])

    gcode = "\n".join(lines) + "\n"
    static_check = validate_lathe_gcode_safety(gcode, stock_od_mm=stock_od_mm)

    written_path = None
    linuxcnc_verify: dict[str, Any] = {"executed": False, "note": "仅完成静态安全边界检查"}
    if output_nc_path:
        p = Path(output_nc_path).expanduser()
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(gcode, encoding="utf-8")
        written_path = str(p)
        verifier = shutil.which("oilfield-cax-linuxcnc-verify")
        if verifier:
            proc = subprocess.run([verifier, str(p)], capture_output=True, text=True, check=False)
            linuxcnc_verify = {
                "executed": True,
                "exit_code": proc.returncode,
                "stdout": proc.stdout.strip(),
                "stderr": proc.stderr.strip(),
            }

    return {
        "draft_only": True,
        "warning": "严禁直接下发真机！必须经工艺员核对刀补/装夹干涉并完成仿真与空运行验证。",
        "citations": [c for c in (rough.get("citation"), finish.get("citation"), groove_tool.get("citation")) if c],
        "static_safety_check": static_check,
        "linuxcnc_verify": linuxcnc_verify,
        "nc_path": written_path,
        "gcode": gcode,
    }
