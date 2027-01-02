# zsh, git, direnv.
{ pkgs, ... }:
{
  programs.zsh = {
    enable = true;
    # the terminal is black and white, so these use weight and underlines:
    # a suggestion is underlined, a command turns bold once it's a real one
    autosuggestion = {
      enable = true;
      highlight = "underline";
    };
    syntaxHighlighting = {
      enable = true;
      styles = {
        unknown-token = "none";
        command = "bold";
        builtin = "bold";
        function = "bold";
        alias = "bold";
        suffix-alias = "bold";
        global-alias = "bold";
        precommand = "bold";
        path = "none";
      };
    };
    history = {
      size = 50000;
      save = 50000;
      ignoreDups = true;
      ignoreSpace = true; # a leading space keeps a command out of history
      share = true;
    };
    shellAliases = {
      nrs = "nixos-rebuild switch --flake ~/.nixos-dotfiles --sudo";
      ncd = "cd ~/.nixos-dotfiles";
      ls = "ls --color=auto";
      grep = "grep --color=auto";
      diff = "diff --color=auto";
      ip = "ip -color=auto";
    };
    initContent = ''
            bindkey -e                # emacs keys, even if $EDITOR is vim

            # ctrl or alt + arrows move by word, + backspace/delete remove one.
            # A / ends a word, so paths go one folder at a time.
            WORDCHARS=''${WORDCHARS//\//}
            for m in 3 5; do          # 3 = alt, 5 = ctrl
              bindkey "^[[1;''${m}D" backward-word
              bindkey "^[[1;''${m}C" forward-word
              bindkey "^[[3;''${m}~" kill-word
            done
            unset m
            bindkey '^H' backward-kill-word      # ctrl+backspace
            bindkey '^[[H' beginning-of-line     # home
            bindkey '^[[F' end-of-line           # end
            bindkey '^[[3~' delete-char          # delete

            # dir in bold; the % is inverted when the last command failed
            PROMPT='%B%~%b %(?.%#.%S%#%s) '

            # LS_COLORS for ls and the completion menu
            # bold: folders   underlined: links   inverted: broken links
            export LS_COLORS='rs=0:di=1:tw=1:ow=1:st=1:ln=4:or=7:mi=7:ex=0:so=0:pi=0:do=0:bd=0:cd=0:su=0:sg=0:ca=0'
            zstyle ':completion:*' menu select
            zstyle ':completion:*' list-colors ''${(s.:.)LS_COLORS}

            # window title: the running command, or the current dir when idle (like fish did)
            autoload -Uz add-zsh-hook
            _title_idle() { print -Pn '\e]2;%~\a' }
            _title_cmd()  { print -n '\e]2;'; print -rn -- "$1"; print -n '\a' }
            add-zsh-hook precmd  _title_idle
            add-zsh-hook preexec _title_cmd
      	  setopt interactive_comments   # allow "# ..." comments in typed/pasted commands
    '';
  };

  services.ssh-agent.enable = true;

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "*".AddKeysToAgent = "yes";
      "server.pharris.io".ProxyCommand = "${pkgs.cloudflared}/bin/cloudflared access ssh --hostname %h";
    };
  };

  programs.git.enable = true;

  # hooks into zsh; nix-direnv caches `use flake` environments
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
}
