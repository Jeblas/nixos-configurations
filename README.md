# nixos-configurations

Declarative NixOS and Home Manager configurations for a small fleet of machines,
organized as a single Nix flake. It covers desktop workstations, ARM single-board
computers, and non-NixOS laptops (Ubuntu and macOS) through standalone Home
Manager profiles.

Inputs are pinned in `flake.lock` and track `nixpkgs-unstable`,
`nix-community/home-manager`, and `NixOS/nixos-hardware`.

## Configurations

The flake exposes the following outputs (hostnames and systems are set in
`flake.nix`):

| Output | System | Role |
|--------|--------|------|
| `nixosConfigurations.tigris` | `x86_64-linux` | Desktop workstation, Hyprland (i9-7900x / NVIDIA; printing and virtualization enabled) |
| `nixosConfigurations.framework13` | `x86_64-linux` | Framework Laptop 13 (AMD Ryzen AI 300), Hyprland, LUKS2/btrfs |
| `nixosConfigurations.rpi2` | `armv7l-linux` | Headless Raspberry Pi 2 (base image) |
| `nixosConfigurations.rpi5` | `aarch64-linux` | Headless Raspberry Pi 5 (base image) |
| `homeConfigurations.jeblas-ubuntu` | `x86_64-linux` | Standalone Linux desktop profile for non-NixOS Ubuntu |
| `homeConfigurations.jeblas-macos` | `aarch64-darwin` | Standalone desktop profile for an Apple Silicon Mac |

Each NixOS host composes three independent choices: a **software image** from
`modules/nixos/`, a **hardware composition** from `hosts/` and `devices/`, and a
list of **active users** (`hostUsers`) drawn from the registry in
`lib/users.nix`. The first user is the primary/greetd session user.

## Requirements

- Nix with flakes enabled (`experimental-features = nix-command flakes` in
  `nix.conf`), either through the [Determinate Systems installer](https://install.determinate.systems/nix)
  or another Nix installation.
- NixOS hosts: `nixos-rebuild` and root access.
- Standalone profiles: the `home-manager` CLI. On a fresh Mac,
  `scripts/bootstrap-macos.sh` installs Nix and the CLI before activating the
  profile.

## Usage

### NixOS hosts

```sh
# Activate a configuration from a checkout of this repo
sudo nixos-rebuild switch --flake .#tigris        # see also build.sh

# Verify a build without switching
nix build --no-link .#nixosConfigurations.tigris.config.system.build.toplevel

# Update the flake inputs
nix flake update
```

Home Manager runs as a NixOS module here: `nixos-rebuild switch` is the only
activation step, and there is no separate `home-manager switch` on these hosts.
User accounts are declarative (`mutableUsers = false`), so change passwords in
`lib/users.nix` and rebuild rather than using `passwd`.

### Ubuntu / macOS (standalone Home Manager)

```sh
home-manager switch --flake .#jeblas-ubuntu       # Ubuntu laptop
home-manager switch --flake .#jeblas-macos        # Apple Silicon MacBook Air

# Build the activation package without installing it
nix build .#homeConfigurations.jeblas-ubuntu.activationPackage
```

On a fresh Mac, run `./scripts/bootstrap-macos.sh` (idempotent; set `REPO_DIR`
to use a different checkout location). For first-time Framework 13 installation
with encrypted btrfs, see [`docs/framework13.md`](docs/framework13.md).

## How it is organized

| Path | Purpose |
|------|---------|
| `flake.nix` | Flake inputs/outputs; composes hosts, images, users, and standalone Home Manager profiles |
| `hosts/` | Per-machine composition roots (hardware config, boot, filesystems, networking) |
| `modules/nixos/` | Layered system images: `base` → `desktop-linux` → `desktop-hyprland` / `desktop-plasma`, plus reusable settings |
| `modules/services/` | Optional daemons: `ssh`, `avahi`, `podman`, `power`, `printing`, `virtualization` |
| `modules/home-manager/` | Pure Home Manager layers; `nixos.nix` binds them to `hostUsers` on NixOS |
| `modules/home-manager/programs/` | Declarative configuration for individual programs |
| `home-manager/packages/` | Shared package lists (`common`, `desktop`, `desktop-linux`, `darwin`) |
| `devices/` | Reusable hardware layers (CPU, GPU, Bluetooth, laptop, Intel laptop) |
| `pkgs/` | Custom derivations, config-bound wrappers, and the local nixpkgs overlay |
| `configs/hypr/` | Hyprland Lua entry point and modules |
| `lib/` | Shared data: `theme.nix` (Flexoki colors and fonts), `users.nix` (user registry) |
| `resources/` | Assets such as wallpapers |
| `scripts/` | Bootstrap helper for macOS |
| `docs/` | Detailed guides and design notes |

System layers chain downward, so importing the deepest image pulls in the
others:

```text
desktop-hyprland.nix ─┐
desktop-plasma.nix  ──┴──> desktop-linux.nix ──> base.nix
                                  └──> services/power.nix, sound.nix
```

Each image appends a Home Manager layer; those chain as well:

```text
hyprland-desktop.nix ──> desktop-linux.nix ──> desktop-base.nix ──> base.nix
```

The layer files are *pure* Home Manager modules, so the same files are imported
directly by the standalone `homeConfigurations` in `flake.nix`.

## Common changes

- **Add a user package:** edit `home-manager/packages/common.nix`, or the
  `desktop.nix` / `desktop-linux.nix` list for a specific layer. If a
  `programs.<name>` module exists in `modules/home-manager/programs/`, enable it
  instead — that module already supplies the package.
- **Exclude a package from one profile:** set
  `myConfig.desktopPackageExcludes = [ "brave" ];` (package `pname`s) in that
  profile's module.
- **Add a system-wide package:** add it to `environment.systemPackages` in the
  relevant `modules/nixos/<image>.nix`.
- **Build a custom package or wrapper:** add `pkgs/<name>/default.nix` or
  `pkgs/wrappers/<name>.nix`; register it in `pkgs/default.nix`. The overlay in
  `pkgs/overlay.nix` exposes it as `pkgs.<name>` to hosts and standalone
  profiles.
- **Change the theme:** edit `lib/theme.nix`; Hyprland window borders in
  `configs/hypr/modules/theme.lua` are updated by hand.
- **Edit Hyprland:** change the relevant module under `configs/hypr/modules/`
  rather than the `hyprland.lua` entry point, then rebuild.
- **Add a user or host:** add an entry to `lib/users.nix` and to the host's
  `hostUsers`, or create `hosts/<name>/default.nix` and a matching
  `nixosConfigurations` block in `flake.nix`.

New `.nix` files must be visible to git before Nix can evaluate them:
`git add -N <file>` is enough before the first rebuild.

## Documentation

- [`docs/structure.md`](docs/structure.md) — architecture, layer composition,
  module-system rules, and common tasks
- [`docs/adding-packages.md`](docs/adding-packages.md) — local derivations,
  overlays, and upstream flake inputs
- [`docs/downstream-repo.md`](docs/downstream-repo.md) — using this repo as a
  base for private/work machines
- [`docs/framework13.md`](docs/framework13.md) — first-time Framework 13 setup
  with LUKS2
- [`docs/ubuntu-profile.md`](docs/ubuntu-profile.md) — non-NixOS profile notes
- [`applications.md`](applications.md) — application inventory
- [`TODO.md`](TODO.md) — remaining work

## License

MIT — see [`LICENSE`](LICENSE).
