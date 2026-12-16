"""Unit tests for oilfield-cax-mcp deterministic lookups and engineering checks."""

from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))

from oilfield_cax_mcp import engineering, kb


def test_kb_lookups_return_citations():
    mat = kb.lookup_material("42CrMo", temp_c=150.0)
    assert mat["found"] is True
    assert "GB/T 3077" in mat["citation"]
    assert mat["yield_strength_at_temp_mpa"] < mat["yield_strength_20c_mpa"]

    og = kb.lookup_oring_groove(3.55, "static_radial")
    assert og["found"] is True
    assert "GB/T 3452.3" in og["citation"]

    pc = kb.lookup_pressure_class("70MPa")
    assert pc["found"] is True
    assert pc["hydrostatic_test_pressure_mpa"] > pc["working_pressure_mpa"]

    tol = kb.lookup_tolerance(89.0, "H7")
    assert tol["found"] is True
    assert tol["upper_deviation_um"] == 35


def test_validate_tubular_geometry_pass_and_fail():
    ok = engineering.validate_tubular_geometry(
        od_mm=89.0, id_mm=65.0, length_mm=600.0,
        material_id="17-4PH", min_allowed_wall_mm=6.0,
        oring_wire_diameter_mm=3.55, groove_depth_mm=2.85, groove_width_mm=4.75,
        mating_bore_mm=89.2,
    )
    assert ok["verdict"] == "PASS"
    assert ok["groove_root_remaining_wall_mm"] == 9.15

    bad = engineering.validate_tubular_geometry(
        od_mm=89.0, id_mm=65.0, length_mm=600.0,
        mating_bore_mm=88.5,
    )
    assert bad["verdict"] == "FAIL"
    assert any("干涉" in msg for msg in bad["issues"])


def test_collapse_and_lubricator_fea(tmp_path: Path):
    col = engineering.run_downhole_collapse_fea(
        od_mm=89.0, id_mm=65.0, length_mm=800.0,
        external_pressure_mpa=60.0, temp_c=150.0, material_id="42CrMo",
        groove_depth_mm=2.85, work_dir=str(tmp_path / 'collapse'),
    )
    assert col["verdict"] == "PASS"
    assert Path(col["generated_files"]["calculix_inp"]).is_file()

    lub = engineering.run_lubricator_pressure_fea(
        od_mm=160.0, id_mm=76.0, length_mm=1500.0, pressure_class="70MPa_10K",
        material_id="35CrMo", work_dir=str(tmp_path / "lubricator"),
    )
    assert lub["verdict"] == "PASS"
    assert Path(lub["generated_files"]["code_aster_comm"]).is_file()


def test_gb_drawing_and_lathe_gcode_draft(tmp_path: Path):
    dxf = tmp_path / "sensor_housing.dxf"
    res = engineering.export_gb_drawing(
        output_dxf_path=str(dxf), part_name="井下传感器外壳", drawing_number="OF-2026-001",
        od_mm=89.0, id_mm=65.0, length_mm=600.0,
    )
    assert res["status"] == "OK"
    assert dxf.is_file() and dxf.stat().st_size > 1000

    nc = tmp_path / "draft.nc"
    g = engineering.generate_lathe_gcode_draft(
        stock_od_mm=95.0, finish_od_mm=89.0, turn_length_mm=200.0,
        material_group="alloy_steel", groove_z_mm=30.0, groove_root_od_mm=83.3, groove_width_mm=4.75,
        output_nc_path=str(nc),
    )
    assert g["draft_only"] is True
    assert g["static_safety_check"]["passed"] is True
    assert "DRAFT ONLY" in g["gcode"]
    assert nc.is_file()
