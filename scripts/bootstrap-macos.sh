#!/usr/bin/env bash
# Bootstrap a macOS laptop: Nix -> Home Manager -> the jeblas-macos image.
#
#   ./scripts/bootstrap-macos.sh
#
# Safe to re-run: every step checks whether it already happened, so an
# interrupted run just picks up where it left off.
#
# Override the checkout location with REPO_DIR=/path/to/repo ./scripts/bootstrap-macos.sh
set -euo pipefail

IMAGE="jeblas-macos"
REPO_URL="https://github.com/Jeblas/nixos-configurations.git"
REPO_DIR="${REPO_DIR:-$HOME/sources/nixos-configurations}"
# The image hardcodes homeDirectory = /Users/<primaryUser> (lib/users.nix),
# so bootstrapping as anyone else would write the profile to the wrong place.
EXPECTED_USER="jeblas"

step() { printf '\n== %s\n' "$*"; }

# ---------------------------------------------------------------------------
step "preflight"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This script is for macOS; use build.sh on a NixOS host." >&2
  exit 1
fi

if [[ "$(id -un)" != "$EXPECTED_USER" ]]; then
  echo "warning: running as '$(id -un)', but the image targets '$EXPECTED_USER'." >&2
  echo "         Log in as $EXPECTED_USER or edit homeDirectory in flake.nix." >&2
fi

# git (and the installer's tar/curl work) need the Command Line Tools.
if ! xcode-select -p >/dev/null 2>&1; then
  echo "Xcode Command Line Tools are missing; macOS will show an install dialog."
  echo "Let it finish, then re-run this script."
  xcode-select --install || true
  exit 1
fi

# ---------------------------------------------------------------------------
step "nix"

# The installer starts a daemon but does not update this shell's PATH.
export PATH="/nix/var/nix/profiles/default/bin:$HOME/.nix-profile/bin:$PATH"

if ! command -v nix >/dev/null 2>&1; then
  echo "Installing Nix (Determinate Systems installer: flakes on by default)."
  echo "This asks for sudo and starts a daemon."
  curl --proto '=https' --tlsv1.2 -LsS https://install.determinate.systems/nix \
    | sh -s -- install
  # Not on PATH in this shell yet.
  export PATH="/nix/var/nix/profiles/default/bin:$HOME/.nix-profile/bin:$PATH"
fi

if ! command -v nix >/dev/null 2>&1; then
  echo "nix is still not on PATH. Open a new shell and re-run this script." >&2
  exit 1
fi
echo "using $(nix --version)"

# Flakes are on by default with Determinate; this covers a plain install too.
mkdir -p "$HOME/.config/nix"
if ! grep -q '^experimental-features' "$HOME/.config/nix/nix.conf" 2>/dev/null; then
  echo 'experimental-features = nix-command flakes' >>"$HOME/.config/nix/nix.conf"
  echo "enabled flakes in ~/.config/nix/nix.conf"
fi

# ---------------------------------------------------------------------------
step "home manager cli"

if command -v home-manager >/dev/null 2>&1; then
  echo "already installed: $(command -v home-manager)"
else
  # The CLI only evaluates and activates the flake, so its own version does not
  # have to match the home-manager input pinned in flake.lock.
  nix profile add github:nix-community/home-manager#home-manager
  export PATH="$HOME/.nix-profile/bin:$PATH"
fi

# ---------------------------------------------------------------------------
step "repository"

if [[ -f "$PWD/flake.nix" ]] && grep -q 'homeConfigurations' "$PWD/flake.nix" 2>/dev/null; then
  REPO_DIR="$PWD"
  echo "using the checkout you are already in: $REPO_DIR"
elif [[ -d "$REPO_DIR/.git" ]]; then
  echo "already cloned: $REPO_DIR"
else
  mkdir -p "$(dirname "$REPO_DIR")"
  git clone "$REPO_URL" "$REPO_DIR"
fi

# ---------------------------------------------------------------------------
step "activate $IMAGE"

cd "$REPO_DIR"
home-manager switch --flake ".#$IMAGE"

# ---------------------------------------------------------------------------
step "verify"

echo "profile:    $(command -v home-manager)"
echo "git identity: $(git config --get user.name || echo '<unset>')"
echo "terminal:   $(command -v ghostty || echo '<not on PATH yet>')"

cat <<EOF

Done. Future switches:

    cd $REPO_DIR && home-manager switch --flake .#$IMAGE

EOF
