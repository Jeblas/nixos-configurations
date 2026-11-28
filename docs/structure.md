# Repository structure

This document explains how the pieces of this flake fit together: what each
directory owns, how a host is composed, and where to make common changes.

Companion documents: [adding-packages.md](adding-packages.md) (GitHub sources,
overlays, and upstream flake inputs), [downstream-repo.md](downstream-repo.md)
(using this repo as a base for private/work machines),
[framework13.md](framework13.md) (first-time Framework 13 setup with LUKS2),
[ubuntu-profile.md](ubuntu-profile.md) (standalone Home Manager profiles for
Ubuntu/macOS), `applications.md` at the repo root (an inventory of installed
applications).

---

## The mental model

Every `nixosConfiguration` answers three orthogonal questions, all expressed
in `flake.nix`:

1. **Which software image?** — an entry from `modules/nixos/`
   (`base`, `desktop-linux`, `desktop-hyprland`, `desktop-plasma`)
2. **Which hardware?** — a host from `hosts/` plus shared `devices/`
3. **Which users are active?** — `hostUsers`, selected from the registry in
   `lib/users.nix`

Everything else hangs off those three.

```nix
tigris = nixpkgs.lib.nixosSystem {
  modules = commonModules ++ [
    ./hosts/tigris                          # hardware
    ./modules/nixos/desktop-hyprland.nix    # software image
    ./modules/nixos/users.nix               # account policy + hostUsers option

    { hostUsers = [ "jeblas" ]; }           # active users (first = primary)

    ./modules/services/printing.nix         # optional extras
    ...
  ];
};
```

---

## Directory map

| Path | Owns | Notes |
|------|------|-------|
| `flake.nix` | Composition: hosts, `specialArgs`, active users; plus the standalone Home Manager profiles for Ubuntu/darwin | The only file that names images, hosts and users together |
| `hosts/` | **Per-host composition roots** | `hosts/tigris` composes hardware files; `hosts/rpi2` and `hosts/rpi5` wrap their `nixos-hardware` modules; `hosts/framework13` uses the Framework AMD AI 300 module |
| `modules/nixos/` | **NixOS image modules**, layered | `desktop-hyprland` → `desktop-linux` → `base`; `desktop-plasma` → `desktop-linux`; also holds reusable root settings (`networking`, `localization`, `nix`, `nixpkgs`, `sound`, `wireless`, `users`) |
| `modules/services/` | **Optional NixOS daemons** | `ssh`, `avahi`, `podman`, `power`, `printing`, `virtualization` |
| `modules/home-manager/` | **Pure HM profile layers** | `nixos.nix` binds the layer list to `hostUsers`; `<layer>.nix` files are also imported directly by standalone `homeConfigurations` |
| `modules/home-manager/programs/` | **Home Manager content** — pure HM attr sets (`programs.*`, `home.*`) | Imported by the layers in `modules/home-manager/` |
| `home-manager/packages/` | **Package lists** reused across HM layers and standalone `homeConfigurations` | `common`, `desktop`, `desktop-linux`, `darwin` (macOS extras, added on top of `common`) |
| `devices/` | **Device layer** shared between hosts | `cpu/` (generic `intel.nix` + model `i9-7900x.nix`), `gpu/nvidia.nix`, `bluetooth.nix`, `laptop.nix` (vendor-neutral lid/suspend, NetworkManager, fwupd), `laptop-intel.nix` (thermald + Intel S3 default) |
| `lib/` | **Pure data imported everywhere** | `theme.nix` (Flexoki colors + fonts), `users.nix` (user registry) |
| `pkgs/` | **Custom derivations and config-bound shell wrappers** | `<name>/default.nix` for applications, `wrappers/` for scripts, `overlay.nix` exposes built packages as `pkgs.<name>` |
| `configs/` | **Non-Nix dotfiles** | Hyprland's Lua entry point and modules, installed by `modules/home-manager/programs/hyprland.nix` |
| `docs/` | This documentation | |
| `build.sh` | `nixos-rebuild switch --flake .#tigris` | |
| `scripts/bootstrap-macos.sh` | Fresh Mac: installs Nix + the Home Manager CLI, clones the repo, activates `homeConfigurations.jeblas-macos` | Idempotent; re-run to resume |

---

## How the layers compose (tigris)

### System side

```
flake.nix
└── modules/nixos/desktop-hyprland.nix      # compositor, greetd, PAM, session tools
    ├── homeLayers = [ ../home-manager/hyprland-desktop.nix ]
    ├── modules/nixos/desktop-linux.nix     # X11, apps, nix-ld, sound
    │   ├── modules/nixos/base.nix          # fonts, base packages, prompt
    │   │   ├── modules/nixos/{networking,localization,nix,nixpkgs}.nix
    │   │   ├── modules/services/{ssh,avahi,podman,power}.nix
    │   │   ├── modules/home-manager/nixos.nix  # ← HM wiring starts here
    │   │   └── homeLayers = [ ../home-manager/base.nix ]
    │   ├── modules/nixos/sound.nix
    │   └── homeLayers = [ ../home-manager/desktop-linux.nix ]
    └── (flake) modules/services/{printing,virtualization}.nix
```

### Hardware side (tigris)

```
hosts/tigris/default.nix                    # composition root
├── nixos-hardware: common-pc, common-pc-ssd        # via specialArgs input
├── hardware-configuration.nix             # not-detected + hostPlatform
├── networking.nix                         # interfaces, DHCP, wireless
├── boot.nix / filesystems.nix             # kernel, bootloader, partitions
├── devices/bluetooth.nix
├── devices/gpu/nvidia.nix                 # + nixos-hardware common-gpu-nvidia-nonprime
└── devices/cpu/i9-7900x.nix               # host model
    └── devices/cpu/intel.nix              # generic + nixos-hardware common-cpu-intel-cpu-only
```

Rule of thumb: **`hosts/` knows which parts a machine has; `devices/` knows how
they work; `nixos-hardware` modules travel with the device file they describe.**

### User side

```
lib/users.nix              registry: users = [ { userName, email,
                           description, uid, hashedPassword } ]
modules/nixos/users.nix    options.hostUsers : listOf (enum registry names)
                           ├── users.users = genAttrs hostUsers → accounts
                           └── (read everywhere else, see below)
flake.nix                  { hostUsers = [ "jeblas" ]; }   # per host
```

`config.hostUsers` is the single source of "who is on this machine":

| consumer | uses it for |
|---|---|
| `modules/nixos/users.nix` | creating the accounts |
| `modules/home-manager/nixos.nix` | `home-manager.users = genAttrs hostUsers …` — every selected user gets the layers listed in `homeLayers` |
| `modules/nixos/desktop-hyprland.nix` | `head` = the greetd session user |
| `modules/services/virtualization.nix` | `head` = who gets the `libvirtd` group |
| `modules/nixos/nix.nix` | `trusted-users` |

Inside a Home Manager module, `config.home.username` identifies *which* of
those users the profile belongs to — `modules/home-manager/programs/base.nix`
uses it to look the entry up in the registry (e.g. for `user.name`/`user.email`).

---

## Module-system rules this repo follows

1. **A NixOS module cannot set top-level `home.*` options.** The
   `modules/home-manager/<layer>.nix` files are *pure* HM modules and set
   `home.*` directly; `modules/home-manager/nixos.nix` is what nests them under
   `home-manager.users.<name>` for a NixOS host. Because the layers carry no
   `home-manager.*` of their own, `flake.nix`'s standalone
   `homeConfigurations` import the very same files. Files in
   `modules/home-manager/programs/` are plain HM modules imported by those
   layers.
2. **Lists merge, they don't override.** `home.packages` and
   `environment.systemPackages` definitions concatenate across modules — that's
   why `base.nix`, `desktop-base.nix` and `hyprland-desktop.nix` in
   `modules/home-manager/` can each contribute a package list.
3. **`specialArgs` carries flake inputs, not config**: `nixpkgsSrc`,
   `hostName`, and `nixos-hardware` (required by `devices/cpu/intel.nix` and
   `devices/gpu/nvidia.nix`). Anything host-specific and declarative belongs
   in an option (like `hostUsers`), not in `specialArgs`.
4. **Where packages go**:
   - system-wide (all users, session-critical): `environment.systemPackages`
     in `modules/nixos/<image>.nix`
   - per user (declarative layers): `home.packages`, fed by
     `home-manager/packages/*.nix` through `modules/home-manager/<layer>.nix`
   - an application that has a `programs.*` module in
     `modules/home-manager/programs/*.nix` is sourced from that module, not
     listed in `home-manager/packages/*.nix` — enabling the module already puts
     the package in `home.packages`, and listing it as well would add it twice.
   - custom derivations and shell wrappers built here go in `pkgs/`; the
     built ones are exposed as `pkgs.<name>` through the local nixpkgs overlay

---

## Common tasks

**Add a package to my user profile**
→ `home-manager/packages/common.nix` (everything), or
`home-manager/packages/desktop.nix` / `home-manager/packages/desktop-linux.nix`
if it belongs to that layer. If the application has a `programs.<name>.enable`
module in `modules/home-manager/programs/`, enable that instead — the module
supplies the package.

**Build or wrap a custom package**
→ `pkgs/<name>/default.nix` for derivations built from source, or
`pkgs/wrappers/<name>.nix` for shell wrappers that close over user
config. `pkgs/default.nix` collects them with `callPackage`;
`pkgs/overlay.nix` exposes the built ones as `pkgs.<name>` to both NixOS hosts
and standalone `homeConfigurations`. Each application folder owns its own
source pin; the Flexoki package also carries the qt6ct palette so the module
does not need the raw checkout. Omarchy's Signed PDF app is in `pkgs/signed`
and is listed in `home-manager/packages/desktop-linux.nix`.
For packages fetched from GitHub — including upstream flakes with their own
overlays — see [adding-packages.md](adding-packages.md).

**Exclude a package from one profile**
→ Set `myConfig.desktopPackageExcludes` in that profile's module in `flake.nix`
(or a host's Home Manager module), e.g. `[ "brave" ]`. Names are package
`pname`s from `home-manager/packages/*.nix`; each list filters them as it is
imported, so this does not force the whole `home.packages` list.

**Add a system-wide package (all users / before login)**
→ `environment.systemPackages` in the relevant `modules/nixos/<image>.nix`.
For work-only packages that must stay private, see
[downstream-repo.md](downstream-repo.md).

**Build on top of this repo from another repo**
→ Follow [downstream-repo.md](downstream-repo.md), especially
[Composing a nixosConfiguration from the building blocks](downstream-repo.md#composing-a-nixosconfiguration-from-the-building-blocks):
a private flake inputs this repo, imports its NixOS/HM module files by path,
passes the expected `specialArgs`, and layers work-only overlays/packages on
top. This keeps private repos and tokens out of the public base.

**Add declarative config for a program**
→ a `modules/home-manager/programs/<name>.nix` module, imported from the
matching `modules/home-manager/<layer>.nix` (in its `imports`; NixOS nests the
layer under `home-manager.users.<name>`, a standalone `homeConfiguration`
imports it directly).

**Edit the Hyprland config**
→ `configs/hypr/hyprland.lua` is only the entry point: it `require`s the files
in `configs/hypr/modules/` (`theme.lua`, `programs.lua`, `monitors.lua`,
`appearance.lua`, `input.lua`, `autostart.lua`, `binds.lua`, `rules.lua`).
Edit the module that owns the change rather than the entry point.
`modules/home-manager/programs/hyprland.nix` installs each file under
`~/.config/hypr/`; rebuild to copy repo changes into the store. Hyprland
watches required files, so `hyprctl reload` is enough after editing an
installed module in place. Load order in the entry point matters: `theme.lua`
applies the mode-dependent general/decoration settings and must load before
`appearance.lua` and `autostart.lua`, which reuse its state.

**Change the color theme / fonts**
→ `lib/theme.nix` holds every hex literal (base scale, 400/600 accents,
dark-theme roles, ANSI rows) plus the font families and per-surface sizes.
Consumers: `modules/home-manager/programs/desktop.nix` (Ghostty, VS Code),
`modules/home-manager/programs/desktop-linux.nix` (GTK, qt6ct, cursor),
`modules/home-manager/programs/hyprland.nix` (wofi, waybar, mako, hyprlock,
hypridle, hyprsunset, and the slurp selection overlay used by the screenshot
wrapper), `modules/home-manager/programs/base.nix` (neovim) and
`configs/hypr/modules/theme.lua` (window borders — update by hand).
Light/dark: the GNOME `color-scheme` preference is the single switch.
`flexoki-toggle` (the wrapper in `pkgs/wrappers/flexoki-toggle.nix`, bound to
SUPER+SHIFT+T in `configs/hypr/modules/theme.lua`, plus a waybar `custom/theme`
module and a wofi/desktop entry defined in
`modules/home-manager/programs/hyprland.nix`) flips it and runs
`hyprctl reload`, which makes `configs/hypr/modules/theme.lua` re-apply
borders/shadow. Ghostty reads the preference directly; GTK4/libadwaita apps
such as Nautilus follow it through a `prefers-color-scheme` media query in the
generated `~/.config/gtk-4.0/gtk.css`, so they switch live instead of staying
on Home Manager's light import. VS Code on Linux ignores
`window.autoDetectColorScheme`, so the toggle writes `workbench.colorTheme`
into its mutable `settings.json` (and seeds the initial dark theme at session
start); the preferred dark/light themes are also declared for platforms where
auto-detection works. Waybar, wofi and mako are Nix-rendered and stay dark
until a rebuild.

**Lock the Hyprland session**
→ `SUPER+L` runs `hyprlock` (keybind in `configs/hypr/modules/binds.lua`). Its
binary and Flexoki-themed `hyprlock.conf` come from
`modules/home-manager/programs/hyprland.nix`; the NixOS PAM service it needs to
accept a password is declared in `modules/nixos/desktop-hyprland.nix`.
`services.hypridle` in the same HM module also locks after 5 minutes and blanks
the outputs 30 seconds later, waking them on activity.

**Night light**
→ `services.hyprsunset` in `modules/home-manager/programs/hyprland.nix`
replaces gammastep. It uses fixed profiles (07:30 → 6500 K, 21:00 → 3500 K)
instead of geographic sunrise/sunset, so there is no geoclue dependency or
location to keep in sync.

**Power management / sleep**
→ `modules/services/power.nix` is in every Linux desktop image (upower +
power-profiles-daemon). A laptop additionally imports `devices/laptop.nix`
from its host composition root: lid/power-button handling goes through
`services.logind.settings.Login.*`, with optional `boot.resumeDevice` for
hibernation. Intel laptops also import `devices/laptop-intel.nix` for thermald
and `mem_sleep_default=deep`; AMD laptops such as `framework13` rely on the
`nixos-hardware` AMD module instead. Only one governor backend
(power-profiles-daemon / tlp / auto-cpufreq / tuned) may be enabled per host.

**Waybar power, battery and Bluetooth modules**
→ `modules/home-manager/programs/hyprland.nix`. `battery` hides itself on
machines with no battery; `bluetooth` opens `blueman-manager` on click
(installed by `devices/bluetooth.nix`); `custom/power` opens a wofi menu for
lock, suspend, hibernate, reboot and shutdown. `custom/wireless` sits next to
`network` and opens `impala` in Ghostty; Impala is a TUI for iwd, which is
enabled in `modules/nixos/wireless.nix` (replacing wpa_supplicant).
Low-battery notifications use `notify-send` from `pkgs.libnotify`, delivered by
the existing mako service.

**OpenCode task-complete notifications**
→ `modules/home-manager/programs/base.nix` enables
`programs.opencode.cli.attention.notifications`, so OpenCode's built-in "done"
event goes to the desktop notification daemon (mako in the Hyprland profile).
Test mako directly from an active session with
`notify-send -a opencode 'OpenCode' 'Task complete'`. `notify-send` comes from
`pkgs.libnotify`, installed in `modules/home-manager/programs/hyprland.nix`.

**Screenshots / snipping a region**
→ `modules/home-manager/programs/hyprland.nix` defines `hypr-screenshot`, a
wrapper around `pkgs.grimblast` (grim + slurp + hyprpicker + wl-copy). It
freezes the frame while you select, copies the PNG to the clipboard *and* saves
it under `~/Pictures/Screenshots`, then notifies through mako. `SLURP_ARGS`
carries the Flexoki colors. Keybinds live in `configs/hypr/modules/binds.lua`:
`SUPER+SHIFT+S` snips a region — drag for a freeform area or click a window to
grab it — `SUPER+Print` grabs the focused monitor, `SUPER+CTRL+Print` all
monitors, and `SUPER+SHIFT+Print` the active window. `Escape` cancels the
selection. No compositor restart is needed: `hyprctl reload` re-reads the Lua
entry point and its modules.

**Greetd login screen**
→ `modules/nixos/desktop-hyprland.nix`. `tuigreet` keeps a host-neutral prompt
(no greeting) with a wider, padded layout, the date/time, a remembered username
and the user menu. The menu is limited to the UID range of this host's
`hostUsers`, so Nix build users (`nixbld1..`, uid 30001+) stay hidden. Its ANSI
colors approximate the Flexoki dark palette; the Linux virtual console cannot
render the exact hex colors from `lib/theme.nix`. Preview a theme from a normal
terminal with `tuigreet --mock`.

**Add an optional service to one host**
→ `modules/services/<name>.nix`, add it to that host's module list in
`flake.nix` (like `printing.nix`).

**Add a user**
→ 1. entry in `lib/users.nix` (`users = [ … ]`; pick a distinct `uid`),
   2. add the name to that host's `hostUsers` in `flake.nix`.
   Accounts and the full HM profile follow automatically.

**Add a host**
→ `hosts/<name>/default.nix` (compose hardware: `hardware-configuration`,
host-specific `boot`/`filesystems`, relevant `devices/*`) plus a new
`nixosConfigurations.<name>` block in `flake.nix` mirroring tigris:
image + host + `./modules/nixos/users.nix` + `hostUsers`.

---

## Conventions and gotchas

- **New `.nix` files must be tracked**: Nix flakes only see *tracked* files.
  After creating one, run `git add -N <file>` or every eval fails with
  "path is not tracked by git".
- **Verify without switching**:
  ```sh
  nix eval --raw .#nixosConfigurations.tigris.config.system.build.toplevel.drvPath
  nix build --no-link .#nixosConfigurations.tigris.config.system.build.toplevel
  ```
  For config-only edits a pure refactor should produce the same drv path;
  after moving files, a changed drv can just reflect the new module paths, so
  compare relevant config options if you need to prove behavior is unchanged.
- **`modules/` vs `hosts/`**: `modules/` holds reusable config fragments and
  images; `hosts/` picks and composes the hardware for one machine.
- **Keep comments honest**: when moving code between modules, the header
  comments in `modules/home-manager/*.nix` and `devices/*` describe what
  travels where — update them with the move.
- Home Manager runs as a NixOS module (`home-manager-jeblas.service`), so
  `nixos-rebuild switch` is the only activation step — there is no separate
  `home-manager switch`.
