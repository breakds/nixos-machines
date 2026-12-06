{ writeShellApplication
, pass
, fuzzel
, wtype
, wl-clipboard
, findutils
, gnused
, coreutils
}:

writeShellApplication {
  name = "pass-fuzzel";
  runtimeInputs = [
    (pass.withExtensions (exts: [ exts.pass-otp ]))
    fuzzel
    wtype
    wl-clipboard
    findutils
    gnused
    coreutils
  ];
  text = builtins.readFile ./pass-fuzzel.sh;
}
