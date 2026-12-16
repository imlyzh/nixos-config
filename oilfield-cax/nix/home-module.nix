{ config, lib, pkgs, ... }:

let
  cfg = config.programs.oilfieldCax;
  bundleRoot = ../.;
  mcpPkg = import ./oilfield-cax-mcp.nix { inherit pkgs; };

  migratedAgentSkills = [
    "reframe" "sharpen" "in-your-own-words" "grill-me" "grilling" "to-questionnaire"
    "deep-research" "research" "show-me" "bro" "diagnosing-bugs" "technical-writing"
    "unslop" "handoff" "wizard"
    "swarm" "arena" "interrogate" "writing-for-agents" "correct" "retro"
    "domain-modeling" "grill-with-docs" "socratic-tutor" "wait-what" "i-have-adhd"
    "find-skills" "benchmark-checklist"
  ];

  customAgentSkills = [
    "cax-guide"
    "standards-lookup"
    "oilfield-tubular-cad"
    "pressure-fea-check"
    "cnc-lathe-safety"
  ];

  mkSkillLink = baseDir: name: {
    name = ".agents/skills/${name}";
    value = {
      source = baseDir + "/${name}";
      recursive = true;
    };
  };

  agentSkillFiles = builtins.listToAttrs (
    (map (mkSkillLink (bundleRoot + "/skills/migrated/agents")) migratedAgentSkills)
    ++ (map (mkSkillLink (bundleRoot + "/skills/custom")) customAgentSkills)
  );

  mkWrappedScript = name: relPath: pkgs.writeShellScriptBin name ''
    export OILFIELD_CAX_HOME="${cfg.workspaceDir}"
    export OILFIELD_CAX_KB_DIR="${cfg.workspaceDir}/kb"
    export OILFIELD_CAX_BUNDLE_ROOT="${bundleRoot}"
    export OILFIELD_CAX_MCP_BIN="${mcpPkg}/bin/oilfield-cax-mcp"
    export PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH="${pkgs.chromium}/bin/chromium"
    export PATH="${cfg.workspaceDir}/npm-global/bin:${mcpPkg}/bin:${pkgs.nodejs}/bin:${pkgs.pnpm}/bin:${pkgs.uv}/bin:${pkgs.poppler-utils}/bin:${pkgs.podman}/bin:${pkgs.apptainer}/bin:$PATH"
    exec ${pkgs.bash}/bin/bash "${bundleRoot}/${relPath}" "$@"
  '';

  wrapperBins = [
    (mkWrappedScript "oilfield-cax-init" "scripts/init-user-env.sh")
    (mkWrappedScript "oilfield-cax-ingest-standards" "scripts/ingest-standards.sh")
    (mkWrappedScript "oilfield-cax-smoke-test" "scripts/smoke-test.sh")
    (mkWrappedScript "oilfield-cax-code-aster" "scripts/code-aster-container.sh")
    (mkWrappedScript "oilfield-cax-linuxcnc-verify" "scripts/linuxcnc-verify.sh")
  ];
in
{
  options.programs.oilfieldCax = {
    enable = lib.mkEnableOption "Per-user Oilfield/Mechanical CAx toolchain, local MCP, and curated skills";

    workspaceDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/oilfield-cax";
      description = "User workspace root for CAx projects, deterministic kb/, standards-inbox/, and QMD index.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = with pkgs; [
      # --- Open-Source CAx Core Toolchain ---
      freecad          # >= 1.0 (TNP fixed) 3D assembly + TechDraw
      gmsh             # FEA mesh generator
      calculix-ccx     # CalculiX FEA solver (static, modal, thermal, collapse/buckling)
      paraview         # pvpython / GUI post-processing contours
      blender          # 4.2+ / 5.x assembly & downhole animation
      librecad         # 2D DXF review & edit
      opencascade-occt # B-Rep CAD kernel runtime

      # --- Python / Node / MCP / Standards Runtime ---
      uv
      python312
      nodejs
      pnpm
      chromium
      poppler-utils
      tesseract
      ffmpeg
      podman
      distrobox
      apptainer

      # --- CLI Utilities ---
      ripgrep
      fd
      jq

      # --- Local Oilfield CAx FastMCP Server ---
      mcpPkg
    ] ++ wrapperBins;

    home.sessionVariables = {
      OILFIELD_CAX_HOME = cfg.workspaceDir;
      OILFIELD_CAX_KB_DIR = "${cfg.workspaceDir}/kb";
      PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH = "${pkgs.chromium}/bin/chromium";
    };

    home.sessionPath = [
      "${cfg.workspaceDir}/npm-global/bin"
      "${config.home.homeDirectory}/.local/bin"
    ];

    # Declaratively deploy 28 migrated agents skills + 5 custom CAx skills + learning-coach + pstack-models.md.
    # Note: ~/.dsh/profiles/* (cordis.patch.yml, package.json, plugins) and LLM API keys are
    # managed dynamically by DeepSeek Harness itself, NOT hardcoded in NixOS/Home Manager.
    home.file = agentSkillFiles // {
      ".dsh/skills/learning-coach" = {
        source = bundleRoot + "/skills/migrated/dsh/learning-coach";
        recursive = true;
      };
      ".agents/pstack-models.md" = {
        source = bundleRoot + "/skills/pstack-models.md";
      };
    };

    # Seed only the user's writable CAx workspace directories, kb/*.yaml, and AGENTS.md (if missing).
    # Does NOT touch ~/.dsh/profiles/desktop/* so DSH retains full ownership of cordis & plugins.
    home.activation.oilfieldCaxWorkspaceSeed = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      export OILFIELD_CAX_HOME="${cfg.workspaceDir}"
      export OILFIELD_CAX_KB_DIR="${cfg.workspaceDir}/kb"
      export OILFIELD_CAX_BUNDLE_ROOT="${bundleRoot}"
      export PATH="${pkgs.coreutils}/bin:$PATH"
      ${pkgs.bash}/bin/bash "${bundleRoot}/scripts/init-user-env.sh" --workspace-only
    '';
  };
}
