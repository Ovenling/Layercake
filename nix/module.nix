{ self, homeManager }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.layercake;
in
{
  options.programs.layercake = {
    enable = lib.mkEnableOption "Layercake Preview and its rendering tools";
    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.layercake;
      defaultText = lib.literalExpression "inputs.layercake.packages.${pkgs.stdenv.hostPlatform.system}.layercake";
      description = "Layercake package containing Preview, the renderer, Lua host and audio analyzer.";
    };
  };

  config = lib.mkIf cfg.enable (
    if homeManager then
      { home.packages = [ cfg.package ]; }
    else
      { environment.systemPackages = [ cfg.package ]; }
  );
}
