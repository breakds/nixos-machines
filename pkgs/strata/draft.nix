{ cacert, runCommand, strata }:

let
  tools = "${strata}/share/strata/tools";
  # Only the draft tensors, read by range from the three checkpoint shards.
  tensors = runCommand "qwen4-draft-tensors" {
    outputHashAlgo = "sha256";
    outputHashMode = "recursive";
    outputHash = "sha256-6kv5gS4HiyDT/Riq0XjwSmMFnebhUnceZS4Mzkzmco0=";
    nativeBuildInputs = [ strata.python ];
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";
  } ''
    python ${tools}/mtp_fetch.py fetch --out raw \
      --repo https://huggingface.co/Qwen/Qwen4-35B-A3B/resolve/e45bb9529f2e6c3f4c2c91984926a3e1619f296d/
    mkdir "$out"
    mv raw/{mtp-manifest.json,tensors} "$out/"
  '';
in runCommand "qwen4-35b-a3b-mtp" {
  nativeBuildInputs = [ strata.python ];
} ''
  python ${tools}/mtp_pack.py --src ${tensors} --experts q8_0 --out draft.gguf
  python ${tools}/mtp_rt.py --gguf draft.gguf --out "$out"
  cp ${strata}/share/strata/data/draft_vocab.bin "$out/draft_vocab.bin"
''
