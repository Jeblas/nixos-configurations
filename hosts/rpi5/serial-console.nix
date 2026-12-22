{ lib, config, ... }:
{
  # sd-image-aarch64 adds console=ttyS0 and console=ttyAMA0 for QEMU/other
  # boards. Neither exists on the Pi 5, and an invalid serial console can stall
  # systemd at Virtual Console Setup. Keep the Pi 5 debug UART and HDMI.
  #
  # mkForce replaces the merged list, so repeat the non-console parameters that
  # other modules contribute.
  boot.kernelParams = lib.mkForce (
    [
      "console=ttyAMA10,115200n8"
      "console=tty0"
      "nohibernate"
    ]
    ++ lib.optional (config.boot.consoleLogLevel != null)
      "loglevel=${toString config.boot.consoleLogLevel}"
    ++ lib.optional (config.boot.initrd.systemd.root != null)
      "root=${config.boot.initrd.systemd.root}"
    ++ lib.optional (config.security.lsm != [ ])
      "lsm=${lib.concatStringsSep "," config.security.lsm}"
  );
}
