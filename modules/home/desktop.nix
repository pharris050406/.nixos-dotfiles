# sway session: dotfiles, bar, dark mode, default apps, xdg dirs.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  home = config.home.homeDirectory;

  # Link straight to the repo instead of copying into the nix store: edits are
  # live (the bar reloads itself when you save), and nvim can write its plugin
  # lockfile. So these follow the repo, not the NixOS generation: to undo a
  # change here, use git.
  live = dir: config.lib.file.mkOutOfStoreSymlink "${home}/.nixos-dotfiles/config-files/${dir}";
in
{
  home.file.".config/sway".source = live "sway";
  home.file.".config/quickshell".source = live "quickshell";
  home.file.".config/nvim".source = live "nvim";
  home.file.".config/foot".source = live "foot";

  home.packages = with pkgs; [
    autotiling
    quickshell
    wmenu
    grim
    slurp
    satty
    wl-clipboard
    cliphist
    libnotify
    brightnessctl
    imv
    sinkvol
  ];

  # sway is started by hand from tty1, so graphical-session.target never comes
  # up on its own; sway's config starts this target, which pulls it in.
  systemd.user.targets.sway-session.Unit = {
    Description = "sway session";
    BindsTo = [ "graphical-session.target" ];
    Wants = [ "graphical-session-pre.target" ];
    After = [ "graphical-session-pre.target" ];
  };

  # Dark windows. dconf is what websites, file pickers and newer apps ask;
  # gtk.colorScheme is for the older ones.
  dconf.settings."org/gnome/desktop/interface".color-scheme = "prefer-dark";
  gtk = {
    enable = true;
    colorScheme = "dark";
  };

  # What opens what, from any app.
  xdg.mimeApps = {
    enable = true;
    defaultApplications =
      let
        open = app: types: lib.genAttrs types (_: [ app ]);
      in
      open "org.pwmt.zathura.desktop" [ "application/pdf" ]
      // open "imv.desktop" [
        "image/png"
        "image/jpeg"
        "image/gif"
        "image/webp"
        "image/avif"
        "image/bmp"
        "image/tiff"
        "image/svg+xml"
      ]
      // open "mpv.desktop" [
        "video/mp4"
        "video/x-matroska"
        "video/webm"
        "video/quicktime"
        "audio/mpeg"
        "audio/flac"
        "audio/ogg"
        "audio/x-wav"
      ]
      // open "firefox.desktop" [
        "text/html"
        "application/xhtml+xml"
        "x-scheme-handler/http"
        "x-scheme-handler/https"
      ]
      // open "thunderbird.desktop" [
        "x-scheme-handler/mailto"
        "message/rfc822"
      ]
      // open "org.qbittorrent.qBittorrent.desktop" [
        "x-scheme-handler/magnet"
        "application/x-bittorrent"
      ];
  };

  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    pictures = "${home}/Pictures";
    music = "${home}/Music";
    download = "${home}/Downloads";
    documents = "${home}/Documents";
    # don't want these folders, so point them at home
    templates = home;
    publicShare = home;
    desktop = home;

    extraConfig = {
      XDG_PLAYLISTS_DIR = "${config.xdg.userDirs.music}/Playlists";
      XDG_SCREENSHOTS_DIR = "${config.xdg.userDirs.pictures}/Screenshots";
      XDG_WALLPAPERS_DIR = "${config.xdg.userDirs.pictures}/Wallpapers";
      XDG_GAMES_DIR = "${home}/Games";
    };
  };
}
