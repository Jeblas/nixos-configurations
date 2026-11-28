{ pkgs, ... }:
{
  services.printing = {
    enable = true; # IPP printer support
    drivers = [ pkgs.hplip ];
  };

  # AirPrint/IPP-Everywhere USB printers and scanners appear as a local IPP
  # queue. Avahi (in modules/nixos/base.nix) handles network discovery.
  services.ipp-usb.enable = true;
}
