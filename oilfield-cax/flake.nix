{
  description = "Portable NixOS + DeepSeek Harness + Open-Source Oilfield/Mechanical CAx Deliverable";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
  };

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; config.allowUnfree = true; };
      mcpPkg = import ./nix/oilfield-cax-mcp.nix { inherit pkgs; };
    in
    {
      nixosModules.default = import ./nix/nixos-module.nix;
      homeManagerModules.default = import ./nix/home-module.nix;

      packages.${system} = {
        oilfield-cax-mcp = mcpPkg;
        default = mcpPkg;
      };

      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [
          freecad
          gmsh
          calculix-ccx
          paraview
          blender
          librecad
          uv
          python312
          nodejs
          pnpm
          podman
          poppler-utils
          mcpPkg
        ];
      };
    };
}
