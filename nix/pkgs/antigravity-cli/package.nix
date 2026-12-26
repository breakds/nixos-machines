{
  lib,
  stdenvNoCC,
  fetchurl,
  makeBinaryWrapper,
  autoPatchelfHook,
  versionCheckHook,
}:
let
  # The release's own manifest, which names each platform's archive and checksum.
  manifest = lib.importJSON ./manifest.json;
  platformKeys = {
    x86_64-linux = "linux-x64";
    aarch64-linux = "linux-arm";
    aarch64-darwin = "darwin-arm";
  };
in
stdenvNoCC.mkDerivation {
  pname = "antigravity-cli";
  inherit (manifest) version;

  src = fetchurl {
    inherit (manifest.platforms.${platformKeys.${stdenvNoCC.hostPlatform.system}}) url sha512;
  };

  sourceRoot = ".";

  strictDeps = true;
  __structuredAttrs = true;

  nativeBuildInputs = [
    makeBinaryWrapper
  ]
  ++ lib.optionals stdenvNoCC.hostPlatform.isElf [ autoPatchelfHook ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 antigravity $out/bin/agy
    wrapProgram $out/bin/agy --set AGY_CLI_DISABLE_AUTO_UPDATE true

    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  meta = {
    description = "Google's Go-based terminal user interface (TUI) agent client";
    homepage = "https://antigravity.google";
    changelog = "https://antigravity.google/changelog";
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = lib.attrNames platformKeys;
    maintainers = with lib.maintainers; [
      adrielvelazquez
      kirillrdy
      u3kkasha
    ];
    mainProgram = "agy";
  };
}
