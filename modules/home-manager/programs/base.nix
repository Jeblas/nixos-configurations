{ config, pkgs, lib, ... }:
let
  # The registry entry for the user this profile belongs to; git identity
  # (and any future per-user bits) come from lib/users.nix.
  registry = (import ../../../lib/users.nix).users;
  me = builtins.head (builtins.filter (u: u.userName == config.home.username) registry);
in
{
  programs.bash = {
    enable = true;
    # Home Manager's completion hook guards with `[[ -v ... ]]`, which macOS's
    # /bin/bash (3.2) cannot parse — the resulting syntax error aborts the rest
    # of .bashrc. Source completion ourselves with tests that both 3.2 and
    # Nix's bash 5 understand; bash-completion already no-ops below 4.2.
    enableCompletion = false;
    bashrcExtra = ''
      if [[ $- == *i* ]]; then
        # bash 4+ only; silently skip these two on macOS's system bash.
        if [ "''${BASH_VERSINFO[0]}" -ge 4 ]; then
          shopt -s globstar checkjobs
        fi
        if [ -z "''${BASH_COMPLETION_VERSINFO:-}" ]; then
          . "${pkgs.bash-completion}/etc/profile.d/bash_completion.sh"
        fi
      fi
    '';
    historyControl = [ "ignoredups" "ignorespace" ];
    initExtra = ''
      PS1="\[\e[36m\]\u@\H\[\e[m\] | \d -- \A\n[\w]\$ "

      compress() {
        local target="''${1:-}"
        if [[ -z "$target" ]]; then
          printf 'usage: compress <path>\n' >&2
          return 2
        fi
        if [[ ! -e "$target" ]]; then
          printf 'compress: no such file or directory: %s\n' "$target" >&2
          return 1
        fi

        local archive="$target.tar.gz"
        if [[ -e "$archive" ]]; then
          printf 'compress: %s already exists\n' "$archive" >&2
          return 1
        fi

        tar -czvf "$archive" -C "$(dirname -- "$target")" "$(basename -- "$target")"
      }

      decompress() {
        local archive="''${1:-}"
        if [[ -z "$archive" ]]; then
          printf 'usage: decompress <archive.tar.gz>\n' >&2
          return 2
        fi
        if [[ ! -f "$archive" ]]; then
          printf 'decompress: no such file: %s\n' "$archive" >&2
          return 1
        fi

        # The archive stores the top-level path, so extract next to the
        # archive rather than into a new directory named after it.
        tar -xzvf "$archive" -C "$(dirname -- "$archive")"
      }
    '';
    shellOptions = [
      "histappend"
      "checkwinsize"
      "extglob"
    ];
    sessionVariables = {
      NNN_PLUG = "v:imgview;p:preview-tui";
      NNN_FIFO = "/tmp/nnn.fifo";
    };
    shellAliases = {
      vim = "nvim";
      ll = "ls -lah";
      la = "ls -A";
      ".." = "cd ..";
      n = "nnn";
      neofetch = "fastfetch";
    };
  };

  programs.git = {
    enable = true;
    settings = {
      user = {
        # Falls back to userName ("jeblas") unless fullName is set in
        # lib/users.nix.
        name = me.fullName or me.userName;
      } // lib.optionalAttrs (me.email != "") {
        email = me.email;
      };
      init.defaultBranch = "main";
      pull.rebase = false;
      core.editor = "nvim";
    };
    ignores = [
      "*~"
      "*.swp"
      ".DS_Store"
    ];
  };

  programs.opencode = {
    enable = true;
    mutableSettings = true;
    cli = {
      theme = {
        mode = "dark";
      };
      # Built-in "done" notifications go through the desktop notification
      # daemon (mako in the Hyprland profile).
      attention = {
        notifications = true;
      };
    };
  };

  programs.neovim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;
    extraConfig = ''
      set number
      " Show whitespace
      " set list
      set ruler
      set ignorecase
      set hlsearch
      set showmatch
      set foldcolumn=1
      syntax enable
      set expandtab
      set smarttab
      " 1 tab == 4 spaces
      set shiftwidth=4
      set tabstop=4
      " Linebreak on 500 chars
      set lbr
      set tw=500
      set mouse=a
      set history=500
      " Set to auto read when a file is modified externally
      set autoread
      au FocusGained,BufEnter * checktime
      " :W sudo saves the file
      command! W execute 'w !sudo tee % > /dev/null' <bar> edit!
    '';
    plugins = with pkgs.vimPlugins; [
      vim-fugitive
      vim-nix
      vim-go
      vim-javascript
      haskell-vim
      typescript-vim
      zig-vim
      vim-json
      vim-toml
      vim-markdown
      vim-protobuf
      rust-vim
      vim-cpp-enhanced-highlight
    ];
  };

  programs.tmux = {
    enable = true;
    clock24 = true;
    mouse = true;
    escapeTime = 500;
  };
}
