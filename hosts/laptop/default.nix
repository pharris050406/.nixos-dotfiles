{ pkgs, ... }:
let
  idle-suspend = pkgs.writeShellApplication {
    name = "idle-suspend";
    runtimeInputs = with pkgs; [
      gnugrep
      playerctl
      systemd
    ];
    text = ''
      grep -qx Discharging /sys/class/power_supply/BAT*/status 2>/dev/null || exit 0
      case $(playerctl -a status 2>/dev/null || true) in
        *Playing*) exit 0 ;;
      esac
      systemctl suspend
    '';
  };
in
{
  imports = [
    ./hardware-configuration.nix
    ./speaker-eq.nix
    ./eq-autoswitch.nix
  ];

  # Nothing was managing power before. This picks the balance between speed and
  # battery: `powerprofilesctl set power-saver | balanced | performance`.
  # UPower is how it finds out whether you're plugged in.
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  # 20 min idle on battery: suspend (lock.nix has already locked by then).
  # Not while music or a video is playing.
  home-manager.users.p.services.swayidle.timeouts = [
    {
      timeout = 1200;
      command = "${idle-suspend}/bin/idle-suspend";
    }
  ];

  # A one-way copy of ~/Documents on p-bsd: nothing that happens there can
  # change the files here.
  home-manager.users.p.services.syncthing.settings.folders."Documents" = {
    path = "/home/p/Documents";
    devices = [ "p-bsd" ];
    type = "sendonly";
  };

  # Lets the GPU decode video instead of the CPU.
  hardware.graphics.extraPackages = with pkgs; [
    intel-media-driver
    vpl-gpu-rt
  ];

  # Framework's BIOS updates: `fwupdmgr refresh`, then `fwupdmgr update`.
  services.fwupd.enable = true;

  home-manager.users.p.home.pointerCursor = {
    enable = true;
    package = pkgs.adwaita-icon-theme;
    name = "Adwaita";
    size = 16;
    gtk.enable = true;
  };
  environment.etc."sway/config.d/laptop.conf".text = ''
    seat seat0 xcursor_theme Adwaita 16
  '';
}
