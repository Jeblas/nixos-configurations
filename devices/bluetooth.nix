{ ... }: {
  hardware.bluetooth.enable = true;

  # Installs blueman-applet/blueman-manager. Waybar's bluetooth module opens
  # the manager on click, so no autostart entry is needed.
  services.blueman.enable = true;
}
