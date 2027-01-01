{ lib, fetchFromGitHub, cudaPackages, cmake, ninja, makeWrapper
, autoAddDriverRunpath, python3 }:

let
  rev = "09a63c28966a905ba28752d74fd99a7ce970c961";
  pythonPackages = with python3.pkgs; [
    numpy jinja2 markupsafe regex pyyaml tqdm pillow psutil
  ];
  python = python3.withPackages (_: pythonPackages);
  versions = builtins.listToAttrs (map (p: lib.nameValuePair p.pname p.version) pythonPackages);
  toolkit = cudaPackages.cudatoolkit;
in cudaPackages.backendStdenv.mkDerivation {
  pname = "basalt-inference";
  version = "0.12.0";

  src = fetchFromGitHub {
    owner = "jesdga95";
    repo = "basalt";
    inherit rev;
    hash = "sha256-SktTP8svKizvH5j4sjXiAiG0ux7fvUBNgEiZUMunPRg=";
  };

  nativeBuildInputs = [ cmake ninja makeWrapper autoAddDriverRunpath ];
  buildInputs = [ toolkit ];

  postPatch = ''
    # The benchmark tools otherwise retain paths into the temporary build tree.
    substituteInPlace cmake/programs.cmake \
      --replace-fail 'BASALT_BENCH_ENGINE="$<TARGET_FILE:basalt>"' "BASALT_BENCH_ENGINE=\"$out/bin/basalt\"" \
      --replace-fail 'BASALT_BENCH_DEVICE="$<TARGET_FILE:basalt-device>"' "BASALT_BENCH_DEVICE=\"$out/bin/basalt-device\"" \
      --replace-fail 'BASALT_BENCH_FIXTURES="''${CMAKE_CURRENT_SOURCE_DIR}/data/bench"' "BASALT_BENCH_FIXTURES=\"$out/data/bench\"" \
      --replace-fail 'BASALT_BENCH_SOURCE_DIR="''${CMAKE_CURRENT_SOURCE_DIR}"' "BASALT_BENCH_SOURCE_DIR=\"$out\""
    substituteInPlace cmake/git_stamp.cmake \
      --replace-fail 'set(_git unknown)' 'set(_git ${builtins.substring 0 10 rev})'
  '';

  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    "-DBASALT_PYTHON_ENV=OFF"
    "-DBASALT_MODELS=deepseek41"
    "-DCMAKE_CUDA_ARCHITECTURES=120"
    "-DCMAKE_CUDA_COMPILER=${toolkit}/bin/nvcc"
    "-DCMAKE_CUDA_HOST_COMPILER=${cudaPackages.backendStdenv.cc}/bin/g++"
    "-DCUDAToolkit_ROOT=${toolkit}"
    # nvcc's Nix profile names its own headers, not the separate runtime headers.
    "-DCMAKE_CUDA_FLAGS=-I${toolkit}/include"
    "-DCMAKE_CXX_FLAGS=-I${toolkit}/include"
  ];
  ninjaFlags = [ "basalt" "basalt-bench" "basalt-vision" ];
  enableParallelBuilding = true;

  doCheck = true;
  nativeCheckInputs = [ python ];
  checkPhase = ''
    runHook preCheck
    (
      cd ..
      ${python}/bin/python -B -m unittest \
        serve.tests.test_config \
        serve.tests.test_deepseek41_dialect \
        serve.tests.test_server
    )
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin"
    cp ../bin/basalt{,-bench,-device,-vision} "$out/bin/"
    # The engine resolves its server and profiles relative to the parent of bin/.
    cp -r ../serve ../tools ../data "$out/"
    # Nix pins the Python environment for this text-only server.
    substituteInPlace "$out/serve/doctor.py" \
      --replace-fail 'wanted = locked_versions((ROOT / "uv.lock").read_text(encoding="utf-8"))' \
        ${lib.escapeShellArg ("wanted = " + builtins.toJSON versions)} \
      --replace-fail 'uv.lock' 'Nix'
    install -Dm644 ../LICENSE "$out/share/licenses/basalt/LICENSE"
    install -Dm644 ../THIRD_PARTY_LICENSES "$out/share/licenses/basalt/THIRD_PARTY_LICENSES"
    wrapProgram "$out/bin/basalt" \
      --prefix PATH : ${lib.makeBinPath [ python toolkit ]} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ cudaPackages.libcublas ]} \
      --set PYTHONDONTWRITEBYTECODE 1
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/basalt" serve --help > /dev/null
    "$out/bin/basalt" doctor --mock-engine
    ${python}/bin/python -c 'import ctypes; ctypes.CDLL("${lib.getLib cudaPackages.libcublas}/lib/libcublasLt.so.13")'
    runHook postInstallCheck
  '';

  passthru = { inherit python; };
  meta = {
    description = "Local MoE inference engine for NVIDIA Blackwell";
    homepage = "https://github.com/jesdga95/basalt";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "basalt";
  };
}
