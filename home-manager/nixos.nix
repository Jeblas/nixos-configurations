# The only NixOS module in this directory: it binds the pure HM layers
# (home-manager/<layer>.nix) to the users this host selects.
#
# Each environment contributes its layer through `homeLayers`; the lists
# concatenate down the environment chain, and the layer files chain too, so a
# host ends up with its full profile. A layer reached twice is evaluated once
# (the module system deduplicates by file).
#
# The layer files themselves stay free of `home-manager.*`, which is what lets
# flake.nix's standalone `homeConfigurations` import them directly.
#
# Imported by environments/base.nix.
{ config, lib, ... }:
{
  options.homeLayers = lib.mkOption {
    type = lib.types.listOf lib.types.path;
    description = ''
      Pure Home Manager layer modules (home-manager/<layer>.nix) to give each
      of this host's users. Every environment appends its own layer; the
      definitions merge down the environment chain.
    '';
  };

  config = {
    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      backupFileExtension = "hm.bkp";

      users = lib.genAttrs config.hostUsers (_name: {
        imports = config.homeLayers;
      });
    };
  };
}
