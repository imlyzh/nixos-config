"""Deterministic YAML knowledge-base loader with mandatory standard citations."""

from __future__ import annotations

import os
from pathlib import Path
from typing import Any

import yaml


def get_kb_dir() -> Path:
    """Resolve KB directory from OILFIELD_CAX_KB_DIR or package default."""
    env_dir = os.environ.get("OILFIELD_CAX_KB_DIR")
    if env_dir:
        p = Path(env_dir).expanduser()
        if p.is_dir():
            return p
    pkg_kb = Path(__file__).resolve().parents[2] / "kb"
    if pkg_kb.is_dir():
        return pkg_kb
    raise FileNotFoundError("Could not locate oilfield-cax kb/ directory")


def _load_yaml(filename: str) -> dict[str, Any]:
    path = get_kb_dir() / filename
    with path.open("r", encoding="utf-8") as fh:
        data = yaml.safe_load(fh)
    if not isinstance(data, dict):
        raise ValueError(f"Invalid YAML root in {path}")
    return data


def format_citation(record: dict[str, Any]) -> str:
    code = record.get("standard_code", "UNSPECIFIED")
    year = record.get("year", "N/A")
    table_ref = record.get("table_ref", "N/A")
    return f"{code}-{year} | {table_ref}"


def _interpolate_derating(table: dict[Any, float], temp_c: float) -> tuple[float, bool]:
    points = sorted((float(k), float(v)) for k, v in table.items())
    if not points:
        return 1.0, True
    if temp_c <= points[0][0]:
        return points[0][1], temp_c < points[0][0]
    if temp_c >= points[-1][0]:
        return points[-1][1], temp_c > points[-1][0]
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if t0 <= temp_c <= t1:
            ratio = (temp_c - t0) / (t1 - t0) if t1 > t0 else 0.0
            return round(v0 + ratio * (v1 - v0), 4), False
    return points[-1][1], True


def list_kb_tables() -> dict[str, Any]:
    kb_dir = get_kb_dir()
    tables: list[dict[str, Any]] = []
    for fname in ("materials.yaml", "oring_grooves.yaml", "pressure_classes.yaml", "turning_tools.yaml", "tolerances.yaml"):
        p = kb_dir / fname
        if p.exists():
            data = _load_yaml(fname)
            meta = data.get("table_meta", {})
            tables.append({
                "file": fname,
                "name": meta.get("name", p.stem),
                "description": meta.get("description", ""),
                "path": str(p),
            })
    return {"kb_dir": str(kb_dir), "tables": tables}


def lookup_material(material_id: str, temp_c: float = 20.0) -> dict[str, Any]:
    data = _load_yaml("materials.yaml")
    materials: dict[str, dict[str, Any]] = data.get("materials", {})
    needle = material_id.strip().lower()
    matched_key = None
    matched_rec = None
    for key, rec in materials.items():
        aliases = [key, *rec.get('aliases', [])]
        if any(str(a).strip().lower() == needle for a in aliases):
            matched_key = key
            matched_rec = rec
            break
    if matched_rec is None:
        return {
            "found": False,
            "query": material_id,
            "available_materials": sorted(materials.keys()),
            "message": "未在本地 kb/materials.yaml 中找到该材料，请检索本地 qmd 标准库或补充确认后的标准值。",
        }
    derating_factor, out_of_range = _interpolate_derating(matched_rec.get("temp_derating_yield", {}), temp_c)
    sy_20 = float(matched_rec["yield_strength_20c_mpa"])
    sy_temp = round(sy_20 * derating_factor, 2)
    return {
        "found": True,
        "material_id": matched_key,
        "group": matched_rec.get("group"),
        "temperature_c": temp_c,
        "density_kg_m3": matched_rec["density_kg_m3"],
        "youngs_modulus_mpa": matched_rec["youngs_modulus_mpa"],
        "poissons_ratio": matched_rec["poissons_ratio"],
        "yield_strength_20c_mpa": sy_20,
        "yield_derating_factor": derating_factor,
        "yield_strength_at_temp_mpa": sy_temp,
        "tensile_strength_20c_mpa": matched_rec["tensile_strength_20c_mpa"],
        "sour_service_max_hrc": matched_rec.get("sour_service_max_hrc"),
        "temperature_extrapolated_warning": out_of_range,
        "citation": format_citation(matched_rec),
        "standard_code": matched_rec.get("standard_code"),
        "year": matched_rec.get("year"),
        "table_ref": matched_rec.get("table_ref"),
        "verification_note": matched_rec.get("verification_note"),
    }


def lookup_oring_groove(wire_diameter_mm: float, application: str = "static_radial") -> dict[str, Any]:
    data = _load_yaml("oring_grooves.yaml")
    grooves: list[dict[str, Any]] = data.get("grooves", [])
    app_norm = application.strip().lower()
    for rec in grooves:
        if abs(float(rec["wire_diameter_mm"]) - wire_diameter_mm) < 0.05 and str(rec["application"]).lower() == app_norm:
            out = dict(rec)
            out["found"] = True
            out["citation"] = format_citation(rec)
            return out
    return {
        "found": False,
        "wire_diameter_mm": wire_diameter_mm,
        "application": application,
        "available_entries": [(g["wire_diameter_mm"], g["application"]) for g in grooves],
        "message": "未在本地 kb/oring_grooves.yaml 检出该线径/工况组合，请查 GB/T 3452.3-2005 本地标准库。",
    }


def lookup_pressure_class(rating: str) -> dict[str, Any]:
    data = _load_yaml("pressure_classes.yaml")
    classes: dict[str, dict[str, Any]] = data.get("pressure_classes", {})
    needle = rating.strip().lower()
    for key, rec in classes.items():
        aliases = [key, *rec.get('aliases', [])]
        if any(str(a).strip().lower() == needle for a in aliases):
            out = dict(rec)
            out["found"] = True
            out["pressure_class"] = key
            out["citation"] = format_citation(rec)
            return out
    return {
        "found": False,
        "query": rating,
        "available_classes": sorted(classes.keys()),
        "message": "未在本地 kb/pressure_classes.yaml 检出该压力等级，请查 API Spec 6A / SY/T 5127。",
    }


def lookup_turning_tool(material_group: str, operation: str = "rough_od") -> dict[str, Any]:
    data = _load_yaml("turning_tools.yaml")
    params: list[dict[str, Any]] = data.get("parameters", [])
    mg = material_group.strip().lower()
    op = operation.strip().lower()
    for rec in params:
        if str(rec["material_group"]).lower() == mg and str(rec["operation"]).lower() == op:
            out = dict(rec)
            out["found"] = True
            out["citation"] = format_citation(rec)
            return out
    return {
        "found": False,
        "material_group": material_group,
        "operation": operation,
        "available_entries": [(p["material_group"], p["operation"]) for p in params],
        "message": "未在本地 kb/turning_tools.yaml 检出该切削参数，须由工艺员提供刀具样本参数。",
    }


def lookup_tolerance(nominal_mm: float, fit_code: str) -> dict[str, Any]:
    data = _load_yaml("tolerances.yaml")
    meta = data.get("table_meta", {})
    bands: list[dict[str, Any]] = data.get("bands", [])
    code = fit_code.strip()
    for band in bands:
        if float(band["min_mm"]) < nominal_mm <= float(band["max_mm"]):
            fits = band.get("fits", {})
            if code in fits:
                low_um, high_um = fits[code]
                return {
                    "found": True,
                    "nominal_mm": nominal_mm,
                    "fit_code": code,
                    "band_mm": [band["min_mm"], band["max_mm"]],
                    "lower_deviation_um": low_um,
                    "upper_deviation_um": high_um,
                    "min_limit_mm": round(nominal_mm + low_um / 1000.0, 4),
                    "max_limit_mm": round(nominal_mm + high_um / 1000.0, 4),
                    "citation": format_citation(meta),
                    "standard_code": meta.get("standard_code"),
                    "year": meta.get("year"),
                    "table_ref": meta.get("table_ref"),
                }
    return {
        "found": False,
        "nominal_mm": nominal_mm,
        "fit_code": fit_code,
        "message": "未在本地 kb/tolerances.yaml 覆盖范围内，请检索本地 GB/T 1800.2-2020 标准库。",
    }
