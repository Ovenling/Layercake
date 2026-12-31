{
  self,
  nixpkgs,
  system,
}:
let
  inherit (nixpkgs) lib;
  pkgs = nixpkgs.legacyPackages.${system};
  package = self.packages.${system}.layercake;
  override = pkgs.writeShellScriptBin "layercake" "exit 1";

  systemPackages =
    module: settings:
    (lib.nixosSystem {
      inherit system;
      modules = [
        module
        {
          boot.isContainer = true;
          system.stateVersion = "26.05";
          programs.layercake = settings;
        }
      ];
    }).config.environment.systemPackages;

  # The module only needs home.packages. Keep the flake usable without a
  # Home Manager input or any per-user configuration at evaluation time.
  homePackages =
    module: settings:
    (lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        module
        {
          options.home.packages = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [ ];
          };
          config.programs.layercake = settings;
        }
      ];
    }).config.home.packages;

  check =
    packages: modules:
    let
      disabled = packages modules.default { };
      enabled = packages modules.layercake { enable = true; };
      custom = packages modules.default {
        enable = true;
        package = override;
      };
    in
    assert !(lib.elem package disabled);
    assert lib.elem package enabled;
    assert lib.elem override custom && !(lib.elem package custom);
    true;
in
assert check systemPackages self.nixosModules;
assert check homePackages self.homeManagerModules;
assert package.drvPath == self.packages.${system}.default.drvPath;
assert self.apps.${system}.default.program == lib.getExe package;
assert self.apps.${system}.layercake.program == lib.getExe package;
pkgs.writeText "layercake-module-evaluation" "ok"
