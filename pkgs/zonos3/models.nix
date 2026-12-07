{ fetchurl, runCommand }:

let
  base = "https://huggingface.co/Zyphra/ZONOS3-Mini/resolve/2921b8821772b0bd10a04456863d21abf9d2f283/gguf";
  file = path: sha256: fetchurl { url = "${base}/${path}"; inherit sha256; };
  backbone = file "backbone-ptq.gguf" "66fceb6d73a8c30bde80249e4112bb308380ab7f3384fa11c8e4048115e4ceec";
  decoder = file "zac-keep2.gguf" "834e5b70b88294afc3c702a478487e0664dcc6b574c16fc6167d72444aabeafd";

  # Shipped reference codes let the server speak without loading a voice encoder.
  imogen = "voices/English/Imogen_en-British_F_1";
  meilin = "voices/Mandarin%20Chinese/Meilin_zh-energetic_F_1";
in runCommand "zonos3-preset-voices-and-weights" {} ''
  mkdir -p "$out/voices"
  ln -s ${backbone} "$out/backbone-ptq.gguf"
  ln -s ${decoder} "$out/zac-keep2.gguf"
  cp ${file "${imogen}.wav" "dde4691a6ccd95f4928fbbc4e2d49089824b264575bc0bf0ac4986dd2f8082c5"} "$out/voices/imogen.wav"
  cp ${file "${imogen}.codes.npy" "c906f6c405c9078607fe9c54cf1b71ef0e112839490499e34bf8791ed1ad7e86"} "$out/voices/imogen.codes.npy"
  cp ${file "${meilin}.wav" "4200f7e397be1ff2a5dac9169daba8338af911e12cf47e925999016d65969612"} "$out/voices/meilin.wav"
  cp ${file "${meilin}.codes.npy" "8a3b3aef695ca75788eea98d94d8580d2147c783f427e08cf4ed2d66ecf5c4c6"} "$out/voices/meilin.codes.npy"
''
