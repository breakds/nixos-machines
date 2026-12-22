{ fetchurl, runCommand, strata }:

let
  repo = "https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/85a51187d937d87d799be9a10fa30732ee31432c";
  shard = fetchurl {
    url = "${repo}/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf";
    sha256 = "513d029c8c267ee07c9d6742dd9958629bb73d4046604524ce3a6734b813120c";
  };
  # Unsloth shares this n-gram table across the IQ4_XS and Q4_K_XL quants.
  ple = fetchurl {
    url = "${repo}/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf";
    sha256 = "419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4";
  };
  mmproj = fetchurl {
    url = "${repo}/mmproj-F16.gguf";
    sha256 = "3805de49141d2695d7d399ec67766b9f9d9b5f7b00050c1f3e78b3793be77ac6";
  };
  control = "${strata}/share/strata";
in runCommand "qwen4-35b-a3b-ud-iq4-xs" {
  nativeBuildInputs = [ strata.python ];
} ''
  mkdir -p "$out"
  python ${control}/tools/qwen4_split_gguf.py --gguf ${shard} --out "$out/trunk.gguf"
  python ${control}/tools/iq_pack.py --gguf "$out/trunk.gguf" --out "$out/pack" --compat-bf16
  PYTHONPATH=${control} python -c 'import sys; from strata_control.qwen4_family import write_uniform_profile; write_uniform_profile(sys.argv[1])' "$out/profile.bin"
  ln -s ${ple} "$out/ple.gguf"
  ln -s ${mmproj} "$out/mmproj.gguf"
  test -s "$out/pack/tokenizer/vocab.json"
  test -s "$out/pack/tokenizer/chat_template.jinja"
''
