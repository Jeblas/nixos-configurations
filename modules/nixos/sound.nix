{ ... }: {
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    # Bluetooth policy belongs to WirePlumber (PipeWire's session manager).
    # The old PulseAudio module-bluetooth-* lines were dead configuration once
    # PipeWire replaced PulseAudio as the sound server.
    wireplumber.extraConfig."10-bluetooth" = {
      "monitor.bluez.properties" = {
        "bluez5.enable-sbc-xq" = true;
        "bluez5.enable-msbc" = true;
        "bluez5.auto-connect" = [ "a2dp_sink" "hfp_hf" ];
      };
    };
  };
}
