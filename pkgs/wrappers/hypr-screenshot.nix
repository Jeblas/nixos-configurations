{ pkgs, lib, theme, homeDirectory, ... }:

pkgs.writeShellScriptBin "hypr-screenshot" ''
  export PATH="${lib.makeBinPath [ pkgs.grimblast pkgs.coreutils ]}:$PATH"
  export XDG_SCREENSHOTS_DIR="${homeDirectory}/Pictures/Screenshots"
  mkdir -p "$XDG_SCREENSHOTS_DIR"

  # slurp: dim the screen, cyan fill, blue border, live dimensions.
  export SLURP_ARGS="-d -b ${theme.black}cc -s ${theme.cyan."400"}22 -c ${theme.blue."400"} -w 2"

  target="''${1:-area}"
  case "$target" in
    area | screen | output | active) ;;
    *)
      echo "usage: hypr-screenshot [area|screen|output|active]" >&2
      exit 2
      ;;
  esac

  # Only the snipping overlay needs a frozen frame; the fixed targets would
  # otherwise capture hyprpicker's own overlay.
  if [ "$target" = area ]; then
    exec grimblast --notify --freeze copysave area
  fi
  exec grimblast --notify copysave "$target"
''
