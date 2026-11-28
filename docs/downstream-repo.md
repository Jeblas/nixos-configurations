# Using this repo as a base from another repo

Use this pattern when a machine (for example a **work laptop**) should inherit
the common desktop setup but add packages, overlays, and settings that must
stay private.

The public base repo holds the shared NixOS/Home Manager layers. The downstream
repo holds only the work-specific bits and its own `flake.lock`.

---

## What the base repo exposes today

`flake.nix` exports:

- `nixosConfigurations.<host>` — complete systems (`tigris`, `framework13`, …)
- `homeConfigurations.<name>` — standalone Ubuntu/macOS profiles

It does **not** yet export reusable `nixosModules.*` / `homeManagerModules.*`
outputs, so a downstream flake imports the base's module files by path:

```nix
"${base}/modules/nixos/desktop-hyprland.nix"
```

Those files use relative `imports`, so all of the base's layers resolve inside
the base flake's store path. You do not need to copy them.

Base modules expect these `specialArgs`:

| Arg | Why |
|-----|-----|
| `nixpkgsSrc` | `modules/nixos/nix.nix` pins the flake registry; `hosts/rpi5` also uses it |
| `nixos-hardware` | hardware modules in `devices/` |
| `hostName` | `modules/nixos/networking.nix` |
| `hostUsers` | option set by a module, not `specialArgs`: `{ hostUsers = [ "jeblas" ]; }` |

The user registry lives in `${base}/lib/users.nix`. A work user must either
already be in that registry or be added upstream.

---

## Composing a nixosConfiguration from the building blocks

A `nixosConfiguration` is just a list of NixOS modules. The base repo's pieces
are deliberately small, so a downstream host picks one item from each row:

| Building block | Path (relative to `${base}/`) | Pulled in by |
|----------------|-------------------------------|--------------|
| **Software image** — pick exactly one | `modules/nixos/base.nix` (headless), `desktop-linux.nix` (X11 + sound + power + fonts), `desktop-hyprland.nix` (compositor + greetd), `desktop-plasma.nix` (Plasma 6) | you list the one you want; it imports the layers below it |
| Root NixOS settings | `modules/nixos/{networking,localization,nix,nixpkgs}.nix` | `base.nix` |
| Home Manager wiring + base layer | `modules/home-manager/nixos.nix`, `modules/home-manager/base.nix` | `base.nix` |
| Accounts | `modules/nixos/users.nix` | you list it, plus a `{ hostUsers = [ ... ]; }` module |
| Hardware composition root | a base host (`hosts/tigris`, `hosts/framework13`, …) **or** a new `./hosts/<work-host>` | you list one |
| Shared device layers | `devices/bluetooth.nix`, `devices/laptop.nix`, `devices/laptop-intel.nix`, `devices/cpu/*`, `devices/gpu/*` | imported by the host file, or by `nixos-hardware` modules |
| Optional services | `modules/services/{ssh,avahi,podman,power}.nix` | already imported by `base.nix` / `desktop-linux.nix` |
| Opt-in services | `modules/services/{printing,virtualization}.nix` | you list them (as `tigris` does) |
| Extra Home Manager config | any pure HM module via `homeLayers` | image layers append theirs; you append work layers |
| Extra packages | `${base}/pkgs/overlay.nix` + work overlays | `modules/nixos/nixpkgs.nix` applies the base overlay; you add work ones |

The image modules are layered, so importing the deepest one pulls in everything
above it:

```
desktop-hyprland.nix ─┐
desktop-plasma.nix  ──┼──> desktop-linux.nix ──> base.nix ──> { networking, localization, nix, nixpkgs, ssh, avahi, podman, home-manager/nixos, homeLayers = [ base ] }
                      │                      └──> { power, sound, homeLayers = [ desktop-linux ] }
                      └──> homeLayers = [ hyprland-desktop ]   (or [ plasma ])
```

Import only the deepest image you need: importing `base.nix` or
`desktop-linux.nix` again is harmless (the module system deduplicates by file)
but redundant. Do not combine `desktop-hyprland.nix` with `desktop-plasma.nix` —
both configure the display/session stack.

### Full example: a work laptop assembled from those blocks

```nix
# flake.nix in the private downstream repo
{
  inputs = {
    base.url = "github:jeblas/nixos-configurations";
    nixpkgs.follows = "base/nixpkgs";
    home-manager.follows = "base/home-manager";
    nixos-hardware.follows = "base/nixos-hardware";

    work-tools = {
      url = "git+ssh://git@github.com/acme/work-tools.git?ref=v1.2.3";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, base, nixpkgs, home-manager, nixos-hardware, work-tools, ... }:
    let
      # Mirrors `commonModules` in the base flake: HM must be present in the
      # evaluation before any homeLayers can be applied.
      commonModules = [ home-manager.nixosModules.home-manager ];
    in
    {
      nixosConfigurations.work-laptop = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";

        # specialArgs are available to every module below, including the
        # base modules imported by path.
        specialArgs = {
          nixpkgsSrc = nixpkgs;           # modules/nixos/nix.nix
          inherit nixos-hardware base work-tools;
          hostName = "work-laptop";       # modules/nixos/networking.nix
        };

        modules = commonModules ++ [
          # 1. Software image (choose one). Replaces the base's ./modules/nixos/...
          "${base}/modules/nixos/desktop-hyprland.nix"

          # 2. Users: accounts from lib/users.nix, homeLayers bound to them.
          "${base}/modules/nixos/users.nix"
          { hostUsers = [ "jeblas" ]; }   # first entry = primary/greetd user

          # 3. Hardware: this repo's composition root for the work laptop.
          ./hosts/work-laptop

          # 4. Opt-in shared services (base/ssh/avahi/podman/power come free).
          "${base}/modules/services/printing.nix"
          "${base}/modules/services/virtualization.nix"

          # 5. Work-only additions: overlays first, then a pure HM layer.
          ./modules/work-overlay.nix
          { homeLayers = [ ./home/work.nix ]; }

          # 6. A new host must set its own stateVersion (base hosts set theirs
          #    in hosts/<name>/default.nix).
          { system.stateVersion = "26.11"; }
        ];
      };
    };
}
```

Module order does not matter: NixOS evaluates the whole list together. Lists
such as `homeLayers`, `nixpkgs.overlays`, `environment.systemPackages` and
`home.packages` **concatenate**, so work layers and overlays add to the base
ones rather than replacing them. Only scalar options (e.g. `hostName`,
`system.stateVersion`) need to be defined once.

`hostUsers` values must exist in the base registry (`${base}/lib/users.nix`),
because `${base}/modules/nixos/users.nix` validates against that fixed list.
Add a new work user there upstream rather than trying to override the registry
from downstream.

### Reuse a base host or compose a downstream host?

- **Reuse** `"${base}/hosts/tigris"` (or `framework13`, …) when the work machine
  really is the same hardware. You inherit that host's boot/filesystem files,
  `networking.nix`, device layers and `stateVersion`, so don't override those
  scalars or enable a conflicting network backend. This is a poor fit for a
  laptop: `hosts/tigris` uses dhcpcd + iwd, while `devices/laptop.nix` expects
  NetworkManager.
- **Compose** a new `./hosts/work-laptop` in the usual case. Put the machine's
  `hardware-configuration.nix`, `nixos-hardware` modules, and the relevant
  `${base}/devices/*` layers there (shown in
  [Work-only hardware composition](#work-only-hardware-composition) below), and
  set `system.stateVersion` in the flake or in that file — not both.

To sanity-check the assembled host before switching:

```sh
nix build --show-trace \
  .#nixosConfigurations.work-laptop.config.system.build.toplevel
```

---

## Minimal downstream flake

The compact version below is the same composition as above, minus the inline
explanations; the following sections expand the hardware, overlay and user
pieces.

```nix
# flake.nix in the private work repo
{
  inputs = {
    base.url = "github:jeblas/nixos-configurations";
    # For local development:
    # base.url = "path:/home/jeblas/git/nixos-configurations";

    nixpkgs.follows = "base/nixpkgs";
    home-manager.follows = "base/home-manager";
    nixos-hardware.follows = "base/nixos-hardware";

    work-tools = {
      url = "git+ssh://git@github.com/acme/work-tools.git?ref=v1.2.3";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, base, nixpkgs, home-manager, nixos-hardware, work-tools, ... }: {
    nixosConfigurations.work-laptop = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";

      specialArgs = {
        nixpkgsSrc = nixpkgs;
        inherit nixos-hardware base work-tools;
        hostName = "work-laptop";
      };

      modules = [
        home-manager.nixosModules.home-manager

        # Shared base config — import files from the base flake source.
        "${base}/modules/nixos/desktop-hyprland.nix" # or desktop-plasma.nix
        "${base}/modules/nixos/users.nix"
        { hostUsers = [ "jeblas" ]; }

        # Optional shared services.
        "${base}/modules/services/printing.nix"

        # Work-only additions from this repo.
        ./hosts/work-laptop
        ./modules/work-overlay.nix
        { homeLayers = [ ./home/work.nix ]; }
      ];
    };
  };
}
```

Why the `follows` lines matter: the base's `home-manager` and `nixos-hardware`
modules are imported by path, but their options are defined by the input
modules. Following the base's inputs keeps one version of nixpkgs/HM/hardware
in the final evaluation instead of several.

---

## Work-only hardware composition

Keep the base's device layers and add work-specific hardware in the downstream
host file:

```nix
# hosts/work-laptop/default.nix
{ base, nixos-hardware, ... }:
{
  imports = [
    nixos-hardware.nixosModules.framework-amd-ai-300-series
    ./hardware-configuration.nix

    "${base}/devices/bluetooth.nix"
    "${base}/devices/laptop.nix"       # lid policy, NetworkManager, fwupd
    "${base}/devices/laptop-intel.nix" # thermald, S3 default (Intel only)
  ];

  system.stateVersion = "26.11";
}
```

For AMD, drop `laptop-intel.nix` and rely on the `nixos-hardware` CPU module
plus `devices/laptop.nix`.

---

## Work-only overlays and packages

Base packages (`pkgs.flexoki-gtk`, `pkgs.signed`, the wrappers, …) are already
available: `${base}/modules/nixos/nixpkgs.nix` applies `${base}/pkgs/overlay.nix`,
and importing the base's image module pulls that file in.

Add work overlays in a downstream NixOS module:

```nix
# modules/work-overlay.nix
{ work-tools, ... }:
{
  nixpkgs.overlays = [
    work-tools.overlays.default

    # A package that lives in this private repo.
    (final: prev: {
      work-vpn-cli = final.callPackage ../pkgs/work-vpn-cli { };
    })
  ];
}
```

If `work-tools` publishes only packages (no overlay), use its output directly
instead:

```nix
{ pkgs, work-tools, ... }:
{
  environment.systemPackages = [
    work-tools.packages.${pkgs.system}.work-vpn-cli
  ];
}
```

Pass the input via `specialArgs` (as in the flake above) so the module can
receive it.

---

## Work-only user packages

This repo's rule is that NixOS modules must not set top-level `home.*`. Put
per-user packages in a **pure Home Manager module** and append it to
`homeLayers`:

```nix
# home/work.nix — pure HM module, no home-manager.* options
{ pkgs, ... }:
{
  home.packages = with pkgs; [ work-vpn-cli ];
}
```

`{ homeLayers = [ ./home/work.nix ]; }` in the NixOS `modules` list (shown
above) hands that layer to every user in `hostUsers`. The base's
`modules/home-manager/nixos.nix` uses `useGlobalPkgs = true`, so packages from
the NixOS overlays are visible here.

---

## Standalone Home Manager on a non-NixOS work machine

The same split works for Ubuntu/macOS:

```nix
homeConfigurations."jeblas-work-ubuntu" = home-manager.lib.homeManagerConfiguration {
  pkgs = import nixpkgs {
    system = "x86_64-linux";
    config.allowUnfree = true;
    overlays = [
      (import "${base}/pkgs/overlay.nix")
      work-tools.overlays.default
      (final: prev: {
        work-vpn-cli = final.callPackage ./pkgs/work-vpn-cli { };
      })
    ];
  };
  modules = [
    "${base}/modules/home-manager/desktop-linux.nix"
    {
      home.username = "jeblas";
      home.homeDirectory = "/home/jeblas";
    }
    ./home/work.nix
  ];
};
```

---

## Build, switch, and update

```sh
# check the derivation without switching
nix build .#nixosConfigurations.work-laptop.config.system.build.toplevel

# activate
nixos-rebuild switch --flake .#work-laptop

# track a newer base or a newer private tool repo
nix flake update base
nix flake update work-tools

# test a local base checkout without editing flake.nix
nix build \
  --override-input base path:/home/jeblas/git/nixos-configurations \
  .#nixosConfigurations.work-laptop.config.system.build.toplevel
```

---

## Privacy and reproducibility

- Keep the downstream repo private; it can contain work-specific host files,
  package recipes, and config.
- **Never commit tokens.** Use an SSH agent for `git+ssh://` inputs, or put
  `access-tokens` in `nix.conf` / `NIX_CONFIG`.
- `flake.lock` contains the private repo URL and exact revision, but no
  credentials. Commit it so rebuilds are reproducible.
- Add new third-party packages using the patterns in
  [adding-packages.md](adding-packages.md); keep work-only ones in the
  downstream repo so the public base stays clean.
