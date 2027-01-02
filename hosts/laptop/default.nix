{ pkgs, ... }: {
  imports = [
    ./hardware-configuration.nix
    ./speaker-eq.nix
    ./eq-autoswitch.nix
  ];

  # Nothing was managing power before. This picks the balance between speed and
  # battery: `powerprofilesctl set power-saver | balanced | performance`.
  services.power-profiles-daemon.enable = true;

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
