{ config, lib, pkgs, ... }:

let
  cfg = config.services.oilfieldCax;
in
{
  options.services.oilfieldCax = {
    enable = lib.mkEnableOption "NixOS system support for Oilfield/Mechanical CAx (nix-ld, Podman, container runtime)";

    nvidiaSupport = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable NVIDIA Container Toolkit for GPU-accelerated Blender/MinerU/Salome-Meca containers.";
    };
  };

  config = lib.mkIf cfg.enable {
    # Dynamic loader libraries needed by Python CAx wheels (build123d/cadquery-ocp, mineru, pychrono)
    # and native Node addons (@tobilu/qmd sqlite/onnx).
    programs.nix-ld = {
      enable = true;
      libraries = with pkgs; [
        stdenv.cc.cc.lib
        zlib
        libGL
        libGLU
        glib
        libx11
        libxext
        libxrender
        libxfixes
        libxi
        libxrandr
        libxcursor
        libxinerama
        libxxf86vm
        libsm
        libice
        libxkbcommon
        fontconfig
        freetype
        dbus
        expat
        sqlite
        openssl
        opencascade-occt
      ];
    };

    # Rootless Podman for containerized Code_Aster (Salome-Meca) and LinuxCNC pure simulation.
    virtualisation.containers.enable = true;
    virtualisation.podman = {
      enable = true;
      defaultNetwork.settings.dns_enabled = true;
    };

    hardware.nvidia-container-toolkit.enable = lib.mkIf cfg.nvidiaSupport true;
  };
}
