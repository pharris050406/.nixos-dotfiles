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
}
