{
  lib,
  rustPlatform,
  cargo-tauri,
  nodejs,
  pnpm_10,
  fetchPnpmDeps,
  pnpmConfigHook,
  pkg-config,
  wrapGAppsHook3,
  glib-networking,
  libayatana-appindicator,
  openssl,
  webkitgtk_4_1,
}:

let
  upstreamPackage =
    if builtins.pathExists ../upstream/package.json then
      lib.importJSON ../upstream/package.json
    else
      throw "calino: upstream/ is empty. Fetch this flake with submodules (git+https://...?submodules=1).";
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "calino";
  inherit (upstreamPackage) version;

  src = ../.;

  cargoRoot = "src-tauri";
  buildAndTestSubdir = finalAttrs.cargoRoot;
  cargoLock.lockFile = ../src-tauri/Cargo.lock;

  # Upstream's node_modules. The hash changes whenever upstream's
  # pnpm-lock.yaml does: after bumping the submodule, build once and copy the
  # "got:" hash from the error into here.
  pnpmRoot = "upstream";
  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version;
    src = ../upstream;
    pnpm = pnpm_10;
    fetcherVersion = 2;
    hash = lib.fakeHash;
  };

  nativeBuildInputs = [
    cargo-tauri.hook
    nodejs
    pnpm_10
    pnpmConfigHook
    pkg-config
    wrapGAppsHook3
  ];

  buildInputs = [
    glib-networking
    libayatana-appindicator
    openssl
    webkitgtk_4_1
  ];

  # tauri.conf.json's beforeBuildCommand goes through the wrapper's
  # package.json, whose pnpm pin would try to download pnpm in the sandbox.
  # Build the web app here instead and tell Tauri to skip the hook.
  tauriBuildFlags = [
    "--config"
    ''{"build":{"beforeBuildCommand":""}}''
  ];

  preBuild = ''
    pnpm --dir upstream build
    node shim/patch-csp.mjs
  '';

  # The tray icon loads libayatana-appindicator with dlopen at runtime.
  preFixup = ''
    gappsWrapperArgs+=(--prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libayatana-appindicator ]})
  '';

  doCheck = false;

  meta = {
    description = "CalDAV/CardDAV calendar client (Tauri desktop build)";
    homepage = "https://github.com/Ivan-Malinovski/calino";
    license = lib.licenses.mit;
    mainProgram = "Calino";
    platforms = lib.platforms.linux;
  };
})
