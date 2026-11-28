# Adding packages from GitHub (overlay or flake)

This repo already applies a local nixpkgs overlay, so there are two good ways to
add software that is not in nixpkgs:

1. **Local derivation + the repo overlay** — best when you want to own the
   build recipe and pin the GitHub revision yourself.
2. **Upstream flake input** — best when the project publishes a Nix flake with
   `packages` and/or `overlays`.

For private work-only software, see [downstream-repo.md](downstream-repo.md).

---

## Choose the right mechanism

| Situation | Use |
|-----------|-----|
| Package is already in nixpkgs | Add it to `home-manager/packages/*.nix`, `environment.systemPackages`, or enable its `programs.*` module |
| Package is in nixpkgs but needs a small tweak | An inline overlay in `modules/nixos/nixpkgs.nix` (example below) |
| GitHub project has no Nix support | `pkgs/<name>/default.nix` + `pkgs/default.nix` (the repo overlay picks it up) |
| GitHub project ships a flake with `overlays.default` | Add a flake input and apply that overlay; the package becomes `pkgs.<name>` |
| GitHub project ships a flake but no overlay | Add a flake input and reference `inputs.<name>.packages.${pkgs.system}.<attr>` directly |
| Private/restricted work repo | Keep the input and packages in a downstream repo; see [downstream-repo.md](downstream-repo.md) |

---

## 1. Local derivation from a GitHub release

### 1.1 Create the package

```nix
# pkgs/fancy-cli/default.nix
{ lib, stdenv, fetchFromGitHub }:

stdenv.mkDerivation rec {
  pname = "fancy-cli";
  version = "1.2.3";

  src = fetchFromGitHub {
    owner = "acme";
    repo = "fancy-cli";
    rev = "v${version}";
    hash = lib.fakeHash; # replace — see "Getting hashes" below
  };

  installPhase = ''
    runHook preInstall
    install -Dm755 ./fancy-cli "$out/bin/fancy-cli"
    runHook postInstall
  '';

  meta = with lib; {
    description = "A useful CLI";
    homepage = "https://github.com/acme/fancy-cli";
    license = licenses.mit;
    mainProgram = "fancy-cli";
    platforms = platforms.linux;
  };
}
```

Use the language-specific builder when one exists; it handles dependencies much
better than a hand-written `installPhase`:

| Project type | Builder | Extra hash to fill |
|--------------|---------|--------------------|
| Go | `buildGoModule` | `vendorHash` |
| Rust | `rustPlatform.buildRustPackage` | `cargoHash` |
| Python | `python3Packages.buildPythonApplication` | `propagatedBuildInputs` |
| Node | `buildNpmPackage` | `npmDepsHash` |

### 1.2 Register it in the local package set

```nix
# pkgs/default.nix
{
  flexoki-gtk = callPackage ./flexoki-gtk { };
  signed = callPackage ./signed { };
  fancy-cli = callPackage ./fancy-cli { };
}
```

No edit to `pkgs/overlay.nix` is needed: it already exports everything from
`pkgs/default.nix` as `pkgs.<name>`.

### 1.3 The overlay is already wired

- NixOS hosts: `modules/nixos/nixpkgs.nix` sets `nixpkgs.overlays`.
- Standalone Home Manager profiles: `flake.nix` passes
  `overlays = [ (import ./pkgs/overlay.nix) ]` to `import nixpkgs`.

If you add another standalone `homeConfigurations` entry, include that same
overlay argument.

### 1.4 Use the package

- user profile: add `pkgs.fancy-cli` to
  `home-manager/packages/common.nix` (or `desktop.nix` /
  `desktop-linux.nix` for a layer-specific tool)
- all users / session-critical: add `pkgs.fancy-cli` to
  `environment.systemPackages` in the relevant `modules/nixos/<image>.nix`

Do not also enable a `programs.<name>` module for the same tool — that module
already adds the package.

### 1.5 Getting hashes

```sh
# SRI hash for fetchFromGitHub
nix flake prefetch 'github:acme/fancy-cli?ref=v1.2.3' --json
# copy the printed narHash/hash into `hash`

# For language builders, put lib.fakeHash in vendorHash/cargoHash/etc.,
# run the build once, then copy the correct hash from the mismatch error:
nix build .#homeConfigurations.jeblas-ubuntu.activationPackage
```

For repos with submodules, use `fetchgit` with `fetchSubmodules = true` instead
of `fetchFromGitHub`.

---

## 2. Small override of an existing package

For a one-line change, an inline overlay is simpler than a whole package folder.
This example from `modules/nixos/nixpkgs.nix` enables nnn's nerd icons:

```nix
nixpkgs.overlays = [
  (import ../../pkgs/overlay.nix)
  (final: prev: {
    nnn = prev.nnn.override { withNerdIcons = true; };
  })
];
```

For a global replacement of a package built from another repo, use
`overrideAttrs`:

```nix
(final: prev: {
  some-tool = prev.some-tool.overrideAttrs (old: {
    patches = (old.patches or [ ]) + [ ./patches/fix.patch ];
  });
})
```

---

## 3. Upstream project ships a Nix flake

### 3.1 Add the input

```nix
# flake.nix
inputs = {
  nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  # ...
  fancy-cli = {
    url = "github:acme/fancy-cli/v1.2.3";
    inputs.nixpkgs.follows = "nixpkgs";
  };
};

outputs = { self, nixpkgs, nixos-hardware, home-manager, fancy-cli, ... }@inputs:
  let
    commonModules = [
      home-manager.nixosModules.home-manager
      ({ ... }: {
        nixpkgs.overlays = [ fancy-cli.overlays.default ];
      })
    ];
  in
  { ... };
```

Check the real output names first:

```sh
nix flake show github:acme/fancy-cli
```

If the overlay is not called `default`, use the name it exposes, e.g.
`fancy-cli.overlays.myOverlay`.

Putting the overlay module in `commonModules` applies it to every NixOS host.
For one host only, add the `{ nixpkgs.overlays = [ ... ]; }` module to that
host's `modules` list instead.

### 3.2 Standalone Home Manager profiles

`flake.nix`'s `homeConfigurations` build their own `pkgs`, so add the overlay
there too:

```nix
pkgs = import nixpkgs {
  system = "x86_64-linux";
  config.allowUnfree = true;
  overlays = [
    (import ./pkgs/overlay.nix)
    fancy-cli.overlays.default
  ];
};
```

### 3.3 No upstream overlay: use the package output directly

```nix
{ pkgs, fancy-cli, ... }:
{
  home.packages = [ fancy-cli.packages.${pkgs.system}.fancy-cli ];
}
```

This is a good choice when you only need one binary and don't want it injected
into every `pkgs` scope. For NixOS modules, pass the input through
`specialArgs` first:

```nix
specialArgs = { nixpkgsSrc = nixpkgs; inherit nixos-hardware fancy-cli; hostName = "tigris"; };
```

---

## 4. Private GitHub repositories

For a work-only repo, do **not** use the public `github:` shorthand with a token
embedded in the URL. Use SSH and let the agent authenticate:

```nix
inputs.work-tool = {
  url = "git+ssh://git@github.com/acme/work-tool.git?ref=v1.2.3";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

Alternatives:

- `git+https://github.com/acme/work-tool.git?ref=...` with credentials from a
  credential helper
- `access-tokens = github.com=<token>` in `nix.conf` or `NIX_CONFIG` — keep the
  token out of `flake.nix` and out of git

`flake.lock` records the exact revision and the repo URL, but no credentials.
Keep the downstream repo private and commit its lockfile.

---

## Checklist

- [ ] `flake.lock` updated (`nix flake lock` / `nix flake update <input>`)
- [ ] Hash is a real `sha256-...`, not `lib.fakeHash`
- [ ] Package registered in `pkgs/default.nix` if it is a local derivation
- [ ] Overlay applied for both NixOS hosts and standalone Home Manager profiles
- [ ] Package added to exactly one of a `programs.*` module or a package list
- [ ] `meta.mainProgram` set for CLI tools
- [ ] `nix build .#nixosConfigurations.tigris.config.system.build.toplevel`
      (or the relevant home configuration) succeeds
