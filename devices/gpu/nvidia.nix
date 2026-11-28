# NVIDIA GPU layer. Requires `nixos-hardware` in specialArgs (see flake.nix).
{ config, lib, pkgs, nixos-hardware, ... }:
let
  # nvidia-sleep.sh switches to VT 63 before suspend and back afterwards.
  # With a Wayland compositor owning DRM that VT flip makes Hyprland drop its
  # DRM master and exit; start-hyprland then relaunches a fresh compositor.
  # VRAM preservation is already handled by NVreg_PreserveVideoMemoryAllocations,
  # so only the /proc/driver/nvidia/suspend write is needed here.
  nvidiaSleepNoVt = pkgs.writeShellScript "nvidia-sleep-no-vt" ''
    set -euo pipefail
    [ -e /proc/driver/nvidia/suspend ] || exit 0
    case "$1" in
      suspend|hibernate|resume) printf '%s\n' "$1" > /proc/driver/nvidia/suspend ;;
      *) exit 1 ;;
    esac
  '';
in
{
  imports = [
    nixos-hardware.nixosModules.common-gpu-nvidia-nonprime
  ];

  # Make sure opengl is enabled
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    # driSupport = true;
  };

  # NVIDIA drivers are unfree.
  nixpkgs.config.allowUnfreePredicate = pkg:
    builtins.elem (lib.getName pkg) [
      "nvidia-x11"
      "nvidia-settings"
    ];

  # Tell Xorg to use the nvidia driver
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {

    # Modesetting is needed for most wayland compositors
    modesetting.enable = true;

    # Use the open source version of the kernel module
    # Only available on driver 515.43.04+
    open = true;

    # Enable the nvidia settings menu
    nvidiaSettings = true;

    # Preserve video memory across sleep and use the nvidia-sleep.sh systemd
    # hooks. The 595 kernel suspend notifier hangs S3 entry on this machine
    # (journal stops right after "PM: suspend entry (deep)"), so opt out of it
    # explicitly instead of relying on the nixpkgs default for open 595+.
    powerManagement = {
      enable = true;
      kernelSuspendNotifier = false;
    };

    moduleParams.nvidia.NVreg_UseKernelSuspendNotifiers = 0;

    # Optionally, you may need to select the appropriate driver version for your specific GPU.
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };

  # Keep the suspend/resume ordering from nixpkgs, but drop the VT switch that
  # kills the Wayland session on resume.
  systemd.services = {
    nvidia-suspend.serviceConfig.ExecStart = lib.mkForce "${nvidiaSleepNoVt} suspend";
    nvidia-hibernate.serviceConfig.ExecStart = lib.mkForce "${nvidiaSleepNoVt} hibernate";
    nvidia-resume.serviceConfig.ExecStart = lib.mkForce "${nvidiaSleepNoVt} resume";
  };

  # Cuda 11.7 for nixOS 23.05
  environment.systemPackages = [
    pkgs.cudaPackages.cudatoolkit
    pkgs.nvtopPackages.full
  ];
}
