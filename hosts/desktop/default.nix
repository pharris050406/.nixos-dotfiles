{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [ ./hardware-configuration.nix ];

  #loads the nvidia kernel module even though there's no X server
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    modesetting.enable = true;
    open = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
    powerManagement.enable = true;
    nvidiaSettings = false;

  };
  environment.sessionVariables = {
    SWAY_UNSUPPORTED_GPU = "1";
    __NV_DISABLE_EXPLICIT_SYNC = "1";
  };

  environment.etc."sway/config.d/desktop.conf".text = ''
    bindsym F8 exec ~/.config/quickshell/scripts/media-ctl.sh cycle

    # night vision for dark games: toggle, then stronger / weaker
    bindsym $mod+n exec nightvision toggle
    bindsym $mod+Prior exec nightvision up
    bindsym $mod+Next exec nightvision down
    bindsym $mod+Shift+n exec nightvision reset
  '';

  # owns the gamma ramps for the session; nightvision talks to it over D-Bus.
  # Starts with sway-session.target, after sway has exported WAYLAND_DISPLAY.
  environment.systemPackages = [ pkgs.nightvision ];
  systemd.user.services.wl-gammarelay = {
    description = "wl-gammarelay-rs gamma daemon";
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.wl-gammarelay-rs}/bin/wl-gammarelay-rs run";
      Restart = "on-failure";
    };
  };

  services.openssh.enable = true;
}
