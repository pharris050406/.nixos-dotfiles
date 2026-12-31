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
