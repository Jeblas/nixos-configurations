{
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    nssmdns6 = true;
    # Advertise this machine and its addresses on mDNS (was publish.enable /
    # publish.addresses before those moved into the raw daemon settings).
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
    };
    openFirewall = true;  # for a WiFi printer
  };
}
