{ pkgs }:

let
  pythonEnv = pkgs.python3.withPackages (ps: with ps; [
    mcp
    pyyaml
    ezdxf
    numpy
    scipy
    matplotlib
    trimesh
    pydantic
    pytest
  ]);
  srcDir = ../oilfield-cax-mcp;
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "oilfield-cax-mcp";
  version = "0.1.0";
  src = srcDir;

  dontBuild = true;

  installPhase = ''
    mkdir -p $out/share/oilfield-cax-mcp $out/bin
    cp -r $src/src $src/kb $src/tests $src/pyproject.toml $out/share/oilfield-cax-mcp/

    cat > $out/bin/oilfield-cax-mcp <<EOF
#!${pkgs.bash}/bin/bash
set -euo pipefail
export PYTHONPATH="$out/share/oilfield-cax-mcp/src''${PYTHONPATH:+:''${PYTHONPATH}}"
export OILFIELD_CAX_KB_DIR="''${OILFIELD_CAX_KB_DIR:-$out/share/oilfield-cax-mcp/kb}"
exec ${pythonEnv}/bin/python -m oilfield_cax_mcp.server "\$@"
EOF
    chmod +x $out/bin/oilfield-cax-mcp

    cat > $out/bin/oilfield-cax-mcp-test <<EOF
#!${pkgs.bash}/bin/bash
set -euo pipefail
export PYTHONPATH="$out/share/oilfield-cax-mcp/src''${PYTHONPATH:+:''${PYTHONPATH}}"
export OILFIELD_CAX_KB_DIR="''${OILFIELD_CAX_KB_DIR:-$out/share/oilfield-cax-mcp/kb}"
exec ${pythonEnv}/bin/pytest -q "$out/share/oilfield-cax-mcp/tests" "\$@"
EOF
    chmod +x $out/bin/oilfield-cax-mcp-test
  '';

  passthru = {
    inherit pythonEnv;
  };
}
