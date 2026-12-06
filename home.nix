{ config, pkgs, lib, ... }:

let
  home = config.home.homeDirectory;
  
  defaultEditor = pkgs.writeShellScriptBin "default-editor" ''
    for editor in hx nvim vi; do
      if command -v "$editor" >/dev/null 2>&1; then
        exec "$editor" "$@"
      fi
    done
    echo "default-editor: none of hx, nvim, or vi is installed" >&2
    exit 127;
  '';

  editor = "${config.home.profileDirectory}/bin/default-editor";

  coreVariables = {
      EDITOR = editor;
      VISUAL = editor;
      SUDO_EDITOR = editor;

      RUST_TOOL_BIN_DIR = "${home}/.local/bin";
      CARGO_DIR = "${home}/.cargo/bin";
      UV_TOOL_BIN_DIR = "${home}/.local/bin";
      UV_TOOL_DIR = "${home}/.local/share/uv/tools";
      UV_PYTHON_INSTALL_DIR = "${home}/.local/share/uv/python";
  };

  localTools = [
    "${home}/.local/bin"
  ];

  # Software Development Toolchains
  softwareDevToolchain = {
    BUN_TOOL_DIR = "${home}/.bun";
    BUN_HOME = "${home}./bun/bin";
  };

  # As GPG_TTY differs per terminal, it cannot be a once-per-session file.
  posixGpgTty = ''
    if [ -t 0 ]; then
     export GPG_TTY="$(tty)"
    fi
  '';
in
{
  home.username = "sealgair";
  home.homeDirectory = "/home/sealgair";

  home.stateVersion = "26.11";

  targets.genericLinux.enable = true;

  # User-level CLI tools only. System, root, and GUI programs live in system package manager.
  home.packages = [
    defaultEditor
    pkgs.atac
    pkgs.bat
    pkgs.bottom
    pkgs.broot
    pkgs.chainsaw
    pkgs.dig
    pkgs.fd
    pkgs.gnupg
    pkgs.helix
    pkgs.hyperfine
    pkgs.just
    pkgs.ouch
    pkgs.nerd-fonts.recursive-mono
    pkgs.nushell
    pkgs.ripgrep
    pkgs.starship
    pkgs.tealdeer
    pkgs.tokei
    pkgs.trippy
    pkgs.trivy
    pkgs.typos-lsp
    pkgs.uv
    pkgs.zellij
  ];

  # Shared Environment

  home.sessionVariables = coreVariables // softwareDevToolchain;
  home.sessionPath = localTools;

  home.shellAliases = {
    tmux = "zellij";
    du = "dust";
    find = "fd";
    grep = "rg";
    ping = "gping";
    strings = "stringsext";
    unzip = "ripunzip -v unzip-file";
  };

  home.sessionVariablesExtra = ''
    if [ -z "''${SSH_AUTH_SOCK:-}" ] && [ -S "''${XDG_RUNTIME_DIR:-}/ssh-agent.socket" ]; then
      export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent.socket"
    fi

    for _key in id_ed25519 id_ecdsa id_rsa; do
      if [ -r "$HOME/.ssh/$_key" ]; then
        export SSH_KEY="$HOME/.ssh/$_key"

        if [ -r "$HOME/.ssh/$_key.pub" ]; then
          export SSH_PUBLIC_KEY="$HOME/.ssh/$_key.pub"
        fi
        break
      fi
    done
    unset _key

    if [ -d "$HOME/.gnupg" ] && command -v gpg >/dev/null 2>&1; then
      export GNUPGHOME="''${GNUPGHOME:-$HOME/.gnupg}"
      _fpr="$(gpg --batch --no-auto-check-trustdb --list-secret-keys --with-colons 2>/dev/null \
      | ${pkgs.gawk}/bin/awk -F: '$1 == "sec" { want = 1 } want && $1 == "fpr" { print $10; exit }')"
      if [ -n "$_fpr" ]; then
        export GPG_KEY_ID="$_fpr"
      fi
      unset _fpr
    fi
  '';

  # Core variables for GUI apps and systemd (to be replaced) user services.
  systemd.user.sessionVariables = coreVariables // {
    PATH = "${lib.concatStringsSep ":"
    localTools}:${config.home.profileDirectory}/bin:$PATH";
  };

  # Shell Configs
  programs.zsh = {
    enable = true;
    package = null;
    enableCompletion = true;
    initContent = posixGpgTty + ''
      # ctrl-x ctrl-e edit the current command line in editor
      autoload -Uz edit-command-line
      zle -N edit-command-line
      bindkey '^x^e' edit-command-line
    '';
  };

  programs.bash = {
    enable = true;
    initExtra = posixGpgTty;
  };

  programs.nushell = {
    enable = true;
    loadSessionVariables = true;

    configFile.source = ./config/nushell/config.nu;
    envFile.source = ./config/nushell/env.nu;

    settings.buffer_editor = editor;

    extraConfig = ''
      if (is-terminal --stdin) {
        $env.GPG_TTY = (^tty | str trim)
      }
    '';
  };

  # Core Program Defaults
  programs.starship.enable = true;
  
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  programs.git = {
    enable = true;
    package = null;
    settings = {
      user.name = "sealgair";
      user.email = "dev@sealgair.dev";
      core.editor = editor;
      merge.conflictstyle = "diff3";
      diff.colorMove = "default";
    };
  };

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      features = "diff-output";
      navigate = true;
      dark = true;
      hyperlinks = true;
      "true-color" = "always";
      "diff-output".line-numbers = true;
      "diff-output".side-by-side = true;
    };
  };

  home.file = {
    ".config/ghostty/config".source = ./config/ghostty/config;
    ".config/helix/config.toml".source = ./config/helix/config.toml;
    ".config/helix/languages.toml".source = ./config/helix/languages.toml;
    ".config/starship.toml".source = ./config/starship.toml;
    ".config/zellij/config.kdl".source = ./config/zellij/config.kdl;
  };

  xdg.configFile."nix/nix.conf".text = ''
    experimental-features = nix-command flakes
  '';
    
 # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;
}
