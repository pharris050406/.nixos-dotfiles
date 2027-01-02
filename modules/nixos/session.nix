# Graphical session: autologin into sway, audio, portals, fonts.
{ lib, pkgs, ... }:
{
  programs.sway = {
    enable = true;
    package = pkgs.sway;
    extraPackages = [ ]; # don't pull in the default foot/dmenu/swaylock set
  };
  security.pam.services.swaylock = { };
  security.pam.services.quickshell-lock = { };

  # tty1 login starts sway right away (bash is the login shell; foot runs zsh)
  programs.bash.loginShellInit = ''
    if [ -z "$WAYLAND_DISPLAY" ] && [ "$XDG_VTNR" = 1 ]; then
      export XDG_CURRENT_DESKTOP=sway XDG_SESSION_TYPE=wayland
      exec sway
    fi
  '';

  # login screen only asks for the password (username already filled in as p)
  services.getty = {
    extraArgs = [ "--skip-login" ];
    loginOptions = "-p -- p";
  };

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    pulse.enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
  };

  xdg.portal = {
    enable = true;
    wlr.enable = true;
	wlr.settings.screencast = {
      chooser_type = "dmenu";
      chooser_cmd = "${pkgs.wmenu}/bin/wmenu -l 10 -p 'Share:'";
    };
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common = {
      default = [ "gtk" ];
      "org.freedesktop.impl.portal.Screenshot" = [ "wlr" ];
      "org.freedesktop.impl.portal.ScreenCast" = [ "wlr" ];
    };
  };

  services.flatpak.enable = true;

  services.tailscale.enable = true;

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    twitter-color-emoji
  ];

  environment.systemPackages = with pkgs; [ foot ];

  # nmtui draws white on blue by default, which a black and white terminal
  # turns into white on white.
  environment.sessionVariables.NEWT_COLORS = lib.concatStringsSep " " [
    "root=white,black"
    "roottext=white,black"
    "helpline=white,black"
    "window=white,black"
    "border=white,black"
    "shadow=black,black"
    "title=white,black"
    "label=white,black"
    "textbox=white,black"
    "acttextbox=black,white"
    "checkbox=white,black"
    "actcheckbox=black,white"
    "entry=white,black"
    "disentry=white,black"
    "listbox=white,black"
    "actlistbox=black,white"
    "sellistbox=white,black"
    "actsellistbox=black,white"
    "button=white,black"
    "actbutton=black,white"
    "compactbutton=black,white"
    "emptyscale=white,black"
    "fullscale=black,white"
  ];
}
