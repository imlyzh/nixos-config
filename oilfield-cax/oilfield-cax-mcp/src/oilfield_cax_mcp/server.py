"""FastMCP stdio server exposing local oilfield/mechanical CAx guardrails and deterministic KB lookups."""

from __future__ import annotations

from typing import Any

from mcp.server.fastmcp import FastMCP

from . import engineering, kb

mcp = FastMCP("oilfield-cax")


@mcp.tool()
def list_kb_tables() -> dict[str, Any]:
    """List available local deterministic engineering YAML lookup tables in kb/."""
    return kb.list_kb_tables()


@mcp.tool()
def lookup_material(material_id: str, temp_c: float = 20.0) -> dict[str, Any]:
    """Look up material mechanical properties and high-temperature yield derating with standard citation."""
    return kb.lookup_material(material_id=material_id, temp_c=temp_c)


@mcp.tool()
def lookup_oring_groove(wire_diameter_mm: float, application: str = "static_radial") -> dict[str, Any]:
    """Look up GB/T 3452.3 O-ring seal groove depth, width, compression, and fill limits (units: mm)."""
    return kb.lookup_oring_groove(wire_diameter_mm=wire_diameter_mm, application=application)


@mcp.tool()
def lookup_pressure_class(rating: str) -> dict[str, Any]:
    """Look up API 6A / SY/T 5127 pressure rating, hydrostatic test pressure, and minimum safety factors."""
    return kb.lookup_pressure_class(rating=rating)


@mcp.tool()
def lookup_turning_tool(material_group: str, operation: str = "rough_od") -> dict[str, Any]:
    """Look up conservative CNC lathe cutting parameters (Vc, feed, DOC, RPM cap) with standard citation."""
    return kb.lookup_turning_tool(material_group=material_group, operation=operation)


@mcp.tool()
def lookup_tolerance(nominal_mm: float, fit_code: str) -> dict[str, Any]:
    """Look up GB/T 1800.2-2020 limit deviations (H7/H8/H9, f7/g6/h6/h8) for a nominal diameter in mm."""
    return kb.lookup_tolerance(nominal_mm=nominal_mm, fit_code=fit_code)


@mcp.tool()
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
    """Mandatory measure-before-report geometry gate: min wall, O-ring groove tolerances, mass, and interference."""
    return engineering.validate_tubular_geometry(
        od_mm=od_mm,
        id_mm=id_mm,
        length_mm=length_mm,
        material_id=material_id,
        min_allowed_wall_mm=min_allowed_wall_mm,
        oring_wire_diameter_mm=oring_wire_diameter_mm,
        groove_depth_mm=groove_depth_mm,
        groove_width_mm=groove_width_mm,
        groove_application=groove_application,
        has_backup_ring=has_backup_ring,
        mating_bore_mm=mating_bore_mm,
        mating_shaft_mm=mating_shaft_mm,
        step_path=step_path,
    )


@mcp.tool()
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
    """Downhole tubular external collapse/buckling check (Lame + API 5C3) and Gmsh/CalculiX deck generator."""
    return engineering.run_downhole_collapse_fea(
        od_mm=od_mm,
        id_mm=id_mm,
        length_mm=length_mm,
        external_pressure_mpa=external_pressure_mpa,
        temp_c=temp_c,
        material_id=material_id,
        groove_depth_mm=groove_depth_mm,
        required_safety_factor=required_safety_factor,
        work_dir=work_dir,
        execute=execute,
    )


@mcp.tool()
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
    """Lubricator internal working & hydrostatic test check + CalculiX/Code_Aster template generator."""
    return engineering.run_lubricator_pressure_fea(
        od_mm=od_mm,
        id_mm=id_mm,
        length_mm=length_mm,
        pressure_class=pressure_class,
        working_pressure_mpa=working_pressure_mpa,
        hydrotest_pressure_mpa=hydrotest_pressure_mpa,
        temp_c=temp_c,
        material_id=material_id,
        work_dir=work_dir,
        emit_code_aster_template=emit_code_aster_template,
    )


@mcp.tool()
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
    """Export GB/T 14689 & GB/T 10609.1 framed DXF drawing via ezdxf (+ optional FreeCAD TechDraw script)."""
    return engineering.export_gb_drawing(
        output_dxf_path=output_dxf_path,
        part_name=part_name,
        drawing_number=drawing_number,
        od_mm=od_mm,
        id_mm=id_mm,
        length_mm=length_mm,
        material_label=material_label,
        sheet_size=sheet_size,
        scale_label=scale_label,
        designer=designer,
        step_path=step_path,
    )


@mcp.tool()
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
    """Generate controlled Fanuc/ISO lathe G-code DRAFT with mandatory warning header & safety check."""
    return engineering.generate_lathe_gcode_draft(
        stock_od_mm=stock_od_mm,
        finish_od_mm=finish_od_mm,
        turn_length_mm=turn_length_mm,
        material_group=material_group,
        groove_z_mm=groove_z_mm,
        groove_root_od_mm=groove_root_od_mm,
        groove_width_mm=groove_width_mm,
        output_nc_path=output_nc_path,
    )


def main() -> None:
    mcp.run(transport="stdio")


if __name__ == "__main__":
    main()
