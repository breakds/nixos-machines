{ lib, stdenv, fetchurl, autoPatchelfHook, autoAddDriverRunpath, makeWrapper, python3 }:

let
  release = "https://github.com/Niko1221/Strata/releases/download/v0.2.29";
  control = fetchurl {
    url = "${release}/strata-control-0.1.78-linux-x86_64.tar.gz";
    sha256 = "5b240a63b304ef15f5d02eb7997ff4a3a58aaa01675b412de74243d9f169eaa8";
  };
  engine = fetchurl {
    url = "${release}/strata-q4-lite-0.1.77-linux-x86_64-cuda-cuda13.tar.gz";
    sha256 = "d158125045a892f4e403f633b00c272c32ff5de99dbc5c36f4581b9a098c7c41";
  };
  python = python3.withPackages (ps: with ps; [
    numpy jinja2 regex pyyaml tqdm requests pillow psutil zstandard
  ]);
in stdenv.mkDerivation {
  pname = "strata-q4-lite";
  version = "0.2.29";
  dontUnpack = true;
  dontStrip = true;
  nativeBuildInputs = [ autoPatchelfHook autoAddDriverRunpath makeWrapper ];
  buildInputs = [ stdenv.cc.cc.lib ];
  autoPatchelfIgnoreMissingDeps = [ "libcuda.so.1" ];
  installPhase = ''
    mkdir -p $out/{bin,lib/strata,share/strata}
    tar xf ${engine} -C $out/bin strata strata-vision
    tar xf ${engine} -C $out/lib/strata --wildcards 'lib*.so*'
    tar xf ${engine} -C $out/share/strata licenses
    tar xf ${control} -C $out/share/strata serve tools strata_control data third_party VERSION
    makeWrapper ${python}/bin/python3 $out/bin/strata-server \
      --add-flags "$out/share/strata/serve/server.py --engine strata"
  '';
  passthru = { inherit python; };
  meta.platforms = [ "x86_64-linux" ];
}
