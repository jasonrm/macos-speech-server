{ lib, stdenvNoCC }:

stdenvNoCC.mkDerivation {
  pname = "speech-server";
  version = "0.1.0";

  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../Package.swift
      ../Package.resolved
      ../Sources
    ];
  };

  # Build relies on the host Xcode toolchain (Swift 6.2, CoreML, Apple Neural
  # Engine, private macOS SDKs) and on SwiftPM fetching deps over the network.
  # __noChroot lets the build reach /usr/bin/xcrun, /Applications/Xcode.app,
  # and the network.
  #
  # Requires `sandbox = relaxed` (Determinate Nix default on macOS). With
  # strict sandbox, run:
  #     nix build . --option sandbox relaxed
  __noChroot = true;

  # The output is a Mach-O binary produced by the Xcode toolchain — keep
  # nixpkgs' fixup phase from rewriting / stripping / re-signing it.
  dontConfigure = true;
  dontPatchShebangs = true;
  dontStrip = true;
  dontFixup = true;

  buildPhase = ''
    runHook preBuild
    export HOME=$TMPDIR/home
    mkdir -p "$HOME" Tests/speech-serverTests/Fixtures
    export PATH=/usr/bin:/bin:/usr/sbin:/sbin:$PATH

    jobs=()
    if [ "''${NIX_BUILD_CORES:-0}" -gt 0 ]; then
      jobs=(-j "$NIX_BUILD_CORES")
    fi

    /usr/bin/xcrun swift build \
      -c release \
      --product speech-server \
      --disable-sandbox \
      --only-use-versions-from-resolved-file \
      --disable-dependency-cache \
      --manifest-cache none \
      --disable-index-store \
      -debug-info-format none \
      --cache-path "$TMPDIR/cache" \
      --config-path "$TMPDIR/config" \
      --security-path "$TMPDIR/security" \
      --scratch-path "$TMPDIR/scratch" \
      "''${jobs[@]}"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin"
    cp "$TMPDIR/scratch/release/speech-server" "$out/bin/speech-server"
    runHook postInstall
  '';

  meta = {
    description = "On-device OpenAI-compatible speech API + Wyoming server for macOS";
    homepage = "https://github.com/dokterbob/macos-speech-server";
    platforms = [ "aarch64-darwin" "x86_64-darwin" ];
    mainProgram = "speech-server";
  };
}
