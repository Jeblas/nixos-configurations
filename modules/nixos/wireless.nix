{ ... }: {
  # iwd owns Wi-Fi association/authentication (Impala is its TUI front-end).
  # DHCP stays with dhcpcd via networking.useDHCP in each machine's
  # networking.nix, exactly as it did with the old wpa_supplicant setup.
  #
  # Do not enable iwd alongside NetworkManager or networking.wireless.
  networking.wireless.iwd = {
    enable = true;
    # Leave General.EnableNetworkConfiguration unset: enabling it would make
    # iwd run its own DHCP client on top of dhcpcd.
  };
}
