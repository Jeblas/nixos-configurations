{
  nixpkgs = {
    config = {
      allowUnfree = true;
    };
    overlays = [
      # Local derivations from pkgs/ become pkgs.flexoki-gtk, pkgs.signed, etc.
      (import ../../pkgs/overlay.nix)
      (final: prev: {
        nnn = prev.nnn.override {
          withNerdIcons = true;
        };
      })
    ];
  };
}
