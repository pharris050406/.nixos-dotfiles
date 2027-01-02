final: prev: {
  dlmusic = final.callPackage ./dlmusic { };
  sinkvol = final.callPackage ./sinkvol { };
  lockscreen = final.callPackage ./lockscreen { };
  nightvision = final.callPackage ./nightvision { };
  nightlight = final.callPackage ./nightlight { };

  # not installed right now; add the name to modules/home/apps.nix to bring one back
  ksa = final.callPackage ./ksa.nix { };
  blender-luxcore = final.callPackage ./blender-luxcore.nix { };

  # wmenu in black and white everywhere it's used (the screen share
  # prompt, the menu script's fallback). Flags given later still win.
  wmenu = final.symlinkJoin {
    inherit (prev.wmenu) name meta;
    paths = [ prev.wmenu ];
    nativeBuildInputs = [ final.makeWrapper ];
    postBuild = ''
      for p in wmenu wmenu-run; do
        wrapProgram $out/bin/$p --add-flags \
          "-N 000000 -n ffffff -M 000000 -m ffffff -S ffffff -s 000000"
      done
    '';
  };
}
