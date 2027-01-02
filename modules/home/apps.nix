# Everything else.
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    ripgrep
    btop
    imagemagick
    cloudflared
    (python3.withPackages (
      ps: with ps; [
        numpy
        scipy
        pillow
      ]
    ))

    libreoffice
    blender-luxcore
    qbittorrent
    (callPackage ../../pkgs/helium.nix { })

    #gameing
    steam
    ksa
    (pkgs.prismlauncher.override {
      jdks = with pkgs; [
        jdk25
        jdk21
        jdk17
      ];
    })
    vesktop
  ];
  # PDFs ($mod+z picks one from ~/Documents). Ctrl+R flips the page to
  # white on black; it always opens as the PDF was made.
  programs.zathura = {
    enable = true;
    options = {
      font = "JetBrainsMono Nerd Font 10";
      default-bg = "#000000";
      default-fg = "#ffffff";
      statusbar-bg = "#000000";
      statusbar-fg = "#ffffff";
      inputbar-bg = "#000000";
      inputbar-fg = "#ffffff";
      completion-bg = "#000000";
      completion-fg = "#ffffff";
      completion-group-bg = "#000000";
      completion-group-fg = "#ffffff";
      completion-highlight-bg = "#ffffff";
      completion-highlight-fg = "#000000";
      index-bg = "#000000";
      index-fg = "#ffffff";
      index-active-bg = "#ffffff";
      index-active-fg = "#000000";
      notification-bg = "#000000";
      notification-fg = "#ffffff";
      notification-error-bg = "#ffffff";
      notification-error-fg = "#000000";
      notification-warning-bg = "#ffffff";
      notification-warning-fg = "#000000";
      render-loading-bg = "#000000";
      render-loading-fg = "#ffffff";
      recolor-lightcolor = "#000000";
      recolor-darkcolor = "#ffffff";
    };
  };
  # mail stuff
  programs.thunderbird = {
    enable = true;
    profiles.default.isDefault = true;
  };

  accounts.email.accounts.pharris = {
    primary = true;
    realName = "paul";
    address = "paul@pharris.io";
    userName = "paul@pharris.io";

    imap = {
      host = "p-bsd.tail15fc24.ts.net";
      port = 993;
      tls.enable = true;
    };

    smtp = {
      host = "p-bsd.tail15fc24.ts.net";
      port = 587;
      tls = {
        enable = true;
        useStartTls = true;
      };
    };

    thunderbird.enable = true;
  };
  # recording
  programs.obs-studio = {
    enable = true;
    plugins = with pkgs.obs-studio-plugins; [
      obs-pipewire-audio-capture # audio from single applications
      obs-vkcapture # Vulkan and OpenGL game capture
      wlrobs # screen capture on wlroots-based compositors
    ];
  };

}
