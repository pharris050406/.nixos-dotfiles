# Night light: $mod+n toggles it. The warmth is set in pkgs/nightlight/nightlight.
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.nightlight ];

  # Owns the gamma ramps for the session; nightlight and the desktop's
  # nightvision talk to it over D-Bus. Starts with sway-session.target, after
  # sway has exported WAYLAND_DISPLAY.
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
}
