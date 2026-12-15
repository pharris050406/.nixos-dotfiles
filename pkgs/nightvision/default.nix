{
  writeShellApplication,
  systemd,
  gawk,
  coreutils,
  libnotify,
}:
writeShellApplication {
  name = "nightvision";
  runtimeInputs = [
    systemd # busctl
    gawk
    coreutils
    libnotify
  ];
  text = builtins.readFile ./nightvision;
}
