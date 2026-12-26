{
  description = "Lyzh's NixOS configurations";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    home-manager.url = "github:nix-community/home-manager/release-25.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rime-ice = {
      url = "github:iDvel/rime-ice";
      flake = false;
    };

    rime-without-ice = {
      url = "github:imlyzh/rime-without-ice";
      flake = false;
    };

    home-config.url = "github:imlyzh/home-manager";
    dotfiles = {
      url = "github:imlyzh/dotfiles";
      flake = false;
    };

    # xremap-flake.url = "github:xremap/nix-flake";
  };

  outputs = { self, nixpkgs, rust-overlay, home-manager, home-config, dotfiles, ... }@inputs:
    let
      desktopTools = { pkgs, ... }: {
        home.packages = [ pkgs.keepassxc ];
        services.syncthing.enable = true;
      };
    in
    {
      nixosConfigurations = {
        "lyzh-great" = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs; };
          modules = [
            ./machines/lyzh-great/configuration.nix
            home-manager.nixosModules.home-manager
            {
              home-manager.useUserPackages = true;
              home-manager.extraSpecialArgs = { inherit inputs; };
              home-manager.users.lyzh = {
                imports = [
                  desktopTools
                  ({config, ...}: {
                    _module.args = {
                      dotfiles=dotfiles;
                    };
                  })
                  ({pkgs, ...}: {
                    nixpkgs.overlays = [ rust-overlay.overlays.default ];
                  })
                  (import "${home-config}/home/home.nix")
                  (import "${home-config}/home/common.nix")
                  (import "${home-config}/home/linux-desktop-apps.nix")
                  (import "${home-config}/home/battlenet-games.nix")
                  ];
              };
              home-manager.backupFileExtension = "backup";
            }
            ({ pkgs, ... }: {
              nixpkgs.overlays = [ rust-overlay.overlays.default ];
              environment.systemPackages = [ pkgs.rust-bin.stable.latest.default ];
            })
            # xremap-flake.nixosModules.default
          ];
        };
        "lyzh-nixos-laptop" = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs; };
          modules = [
            ./machines/lyzh-nixos-laptop/configuration.nix
            # ./services/matrix-services.nix
            home-manager.nixosModules.home-manager
            {
              # Rime must be able to write compiled dictionaries to build/.
              home-manager.extraSpecialArgs.inputs = inputs // {
                rime-ice = nixpkgs.legacyPackages.x86_64-linux.runCommand "rime-ice-config" {} ''
                  mkdir -p "$out"
                  shopt -s dotglob
                  for item in ${inputs.rime-ice}/*; do
                    if [ "$(basename "$item")" != build ]; then
                      ln -s "$item" "$out/"
                    fi
                  done
                '';
              };
              home-manager.users.lyzh = {
                imports = [
                  desktopTools
                  ({config, ...}: {
                    _module.args = {
                      dotfiles=dotfiles;
                    };
                  })
                  ({pkgs, ...}: {
                    nixpkgs.overlays = [ rust-overlay.overlays.default ];
                  })
                  (import "${home-config}/home/home.nix")
                  (import "${home-config}/home/common.nix")
                  (import "${home-config}/home/linux-desktop-apps.nix")
                  (import "${home-config}/home/battlenet-games.nix")
                  ];
              };
              home-manager.backupFileExtension = "backup";
            }
            ({ pkgs, ... }: {
              nixpkgs.overlays = [ rust-overlay.overlays.default ];
              environment.systemPackages = [ pkgs.rust-bin.stable.latest.default ];
            })
            # xremap-flake.nixosModules.default
          ];
        };
        "lyzh-nixos-workstation" = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs; };
          modules = [
            ./machines/lyzh-nixos-workstation/configuration.nix
            ./services/matrix-services.nix
            ./oilfield-cax/nix/nixos-module.nix
            {
              services.oilfieldCax = {
                enable = true;
                nvidiaSupport = true;
              };
            }
            home-manager.nixosModules.home-manager
            {
              home-manager.extraSpecialArgs = { inherit inputs; };
              home-manager.users.lyzh = {
                imports = [
                  desktopTools
                  ({config, ...}: {
                    _module.args = {
                      dotfiles=dotfiles;
                    };
                  })
                  ({pkgs, ...}: {
                    nixpkgs.overlays = [ rust-overlay.overlays.default ];
                  })
                  (import "${home-config}/home/home.nix")
                  (import "${home-config}/home/common.nix")
                  (import "${home-config}/home/linux-desktop-apps.nix")
                  (import "${home-config}/home/battlenet-games.nix")
                  ];
              };
              home-manager.users.liuchun = { pkgs, ... }: {
                imports = [
                  ./oilfield-cax/nix/home-module.nix
                ];

                home = {
                  username = "liuchun";
                  homeDirectory = "/home/liuchun";
                  stateVersion = "25.11";
                };

                nixpkgs.config.allowUnfree = true;
                programs.home-manager.enable = true;

                programs.zsh = {
                  enable = true;
                  oh-my-zsh = {
                    enable = true;
                    plugins = [ "git" ];
                    theme = "robbyrussell";
                  };
                };

                programs.bash.enable = true;
                programs.git.enable = true;

                home.packages = with pkgs; [
                  firefox
                  vscode
                  kitty
                  noto-fonts-cjk-sans
                ];

                programs.oilfieldCax.enable = true;
              };
              home-manager.backupFileExtension = "backup";
            }
            ({ pkgs, ... }: {
              nixpkgs.overlays = [ rust-overlay.overlays.default ];
              environment.systemPackages = [ pkgs.rust-bin.stable.latest.default ];
            })
            # xremap-flake.nixosModules.default
          ];
        };

      };
    };
}
