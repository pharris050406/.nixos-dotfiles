# Screen lock: the Quickshell lock screen (config-files/quickshell/lock.qml),
# via the `lockscreen` script, which falls back to swaylock if it ever fails.
# Locks after 5 min idle and before every sleep (closing the lid suspends, so
# that locks too); screens go off after 10 min. $mod+Escape locks by hand.
# Fullscreen windows (videos) hold off the idle timer: see the sway config.
{ pkgs, ... }:
let
  lock = "${pkgs.lockscreen}/bin/lockscreen";
  swaymsg = "${pkgs.sway}/bin/swaymsg";
in
{
  home.packages = [ pkgs.lockscreen ];

  # The fallback, in the same colours.
  programs.swaylock = {
    enable = true;
    settings = {
      color = "000000";
      font = "JetBrainsMono Nerd Font";
      indicator-radius = 90;
      indicator-thickness = 3;
      ignore-empty-password = true;
      show-failed-attempts = true;

      # a white ring; keys cut notches in it; it fills in when the password's wrong
      inside-color = "000000";
      inside-clear-color = "000000";
      inside-ver-color = "000000";
      inside-wrong-color = "ffffff";
      line-color = "00000000";
      line-clear-color = "00000000";
      line-ver-color = "00000000";
      line-wrong-color = "00000000";
      separator-color = "00000000";

      ring-color = "ffffff";
      ring-clear-color = "ffffff";
      ring-ver-color = "ffffff";
      ring-wrong-color = "ffffff";
      key-hl-color = "000000";
      bs-hl-color = "000000";

      text-color = "ffffff";
      text-clear-color = "ffffff";
      text-ver-color = "ffffff";
      text-wrong-color = "000000";
    };
  };

  services.swayidle = {
    enable = true;
    systemdTargets = [ "sway-session.target" ];
    events = {
      before-sleep = lock;
      lock = lock;
    };
    timeouts = [
      {
        timeout = 300;
        command = lock;
      }
      {
        timeout = 600;
        command = "${swaymsg} 'output * power off'";
        resumeCommand = "${swaymsg} 'output * power on'";
      }
    ];
  };
}
