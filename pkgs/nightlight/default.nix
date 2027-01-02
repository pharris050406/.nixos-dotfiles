{
  writeShellApplication,
  systemd,
  gawk,
}:
writeShellApplication {
  name = "nightlight";
  runtimeInputs = [
    systemd # busctl
    gawk
  ];
  text = builtins.readFile ./nightlight;
}
