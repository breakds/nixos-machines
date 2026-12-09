{ lib, stdenv, fetchFromGitHub, rustPlatform, cargo, rustc, cmake, ninja, git
, shaderc, spirv-headers, vulkan-headers, vulkan-loader }:

let
  # Use the revisions pinned by the ZONOS3-Mini submodules.
  ggml = fetchFromGitHub {
    owner = "ggml-org";
    repo = "ggml";
    rev = "a05c9922613c6a2230dbb1d0de679519ecafb4f0";
    hash = "sha256-a/NtFGX7jYITnj6EWE6+H2eyhsKutn0k4IiStihOagA=";
  };
  textnorm = fetchFromGitHub {
    owner = "Zyphra";
    repo = "zyphra-textnorm";
    rev = "bc3157c0e213bed7ee608c36c4e102f76994383b";
    hash = "sha256-LmnoINGwZj+qv+lTRuBohj/J5eQAkJhms4UVikjedkg=";
  };
in stdenv.mkDerivation {
  pname = "zonos3-server";
  version = "0-unstable-2026-12-04";
  src = fetchFromGitHub {
    owner = "Zyphra";
    repo = "ZONOS3-Mini";
    rev = "aaa1a9887046592759f950d60931141ff759a5ed";
    hash = "sha256-kIPw6CLmvmbV7IQVWbi6RN+Plki7dKNmNa7O66YDu2c=";
  };
  # Three codec silence frames let a final consonant or vowel decay before EOF.
  patches = [ ./codec-tail.patch ];
  cargoRoot = "third_party/zyphra-textnorm";
  cargoDeps = rustPlatform.fetchCargoVendor {
    src = textnorm;
    hash = "sha256-iwQfQ3y4vka57hNBwdIbtrazpBSSeclkqjCabA9rGQ8=";
  };
  postUnpack = ''
    cp -r --no-preserve=mode ${ggml}/. "$sourceRoot/servers/ggml/ggml/"
    cp -r --no-preserve=mode ${textnorm}/. "$sourceRoot/third_party/zyphra-textnorm/"
  '';
  nativeBuildInputs = [ cmake ninja git shaderc cargo rustc rustPlatform.cargoSetupHook ];
  buildInputs = [ vulkan-headers vulkan-loader spirv-headers ];
  cmakeDir = "../servers/ggml";
  cmakeFlags = [ "-DGGML_VULKAN=ON" "-DGGML_NATIVE=OFF" "-DBUILD_SHARED_LIBS=OFF" ];
  ninjaFlags = [ "zonos3-server" ];
  installPhase = ''
    runHook preInstall
    install -Dm755 zonos3-server "$out/bin/zonos3-server"
    runHook postInstall
  '';
  meta = {
    description = "Zyphra's native ZONOS3-Mini speech synthesis server with Vulkan";
    homepage = "https://github.com/Zyphra/ZONOS3-Mini";
    license = lib.licenses.asl20;
    platforms = [ "x86_64-linux" ];
    mainProgram = "zonos3-server";
  };
}
