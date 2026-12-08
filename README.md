this repo simply provides desktop builds (windows + linux) for the web-based [`calino` app](https://github.com/Ivan-Malinovski/calino). all credits and kudos to the authors of the original app.

the app itself is untouched: it lives in the `upstream/` submodule, and this repo only adds a [tauri](https://tauri.app) shell around it. the version number of each build is the upstream version it was built from.

# installation

grab the files from the [latest release](../../releases/latest).

## windows

- **installer:** `Calino_<version>_x64-setup.exe`. installs for the current user only, no admin rights needed. an `.msi` is also provided for managed deployments.
- **portable:** `Calino_<version>_x64-portable.exe`. a single executable, no installation; just run it.

both need the microsoft edge webview2 runtime, which ships with windows 10 and 11 (the installer fetches it if missing).

the builds are not code-signed, so windows smartscreen may warn on first launch: click _more info → run anyway_.

## linux

- **appimage (portable):** `Calino_<version>_amd64.AppImage`
  ```sh
  chmod +x Calino_*.AppImage
  ./Calino_*.AppImage
  ```
- **debian/ubuntu:** `sudo apt install ./Calino_<version>_amd64.deb`
- **fedora/opensuse:** `sudo dnf install ./Calino-<version>-1.x86_64.rpm`

## nixos (flake)

add the flake to your system flake. the `?submodules=1` is required: the app source is a git submodule, and `github:` urls do not fetch submodules.

```nix
{
  inputs = {
    calino = {
      url = "git+https://github.com/haykh/calino-desktop?submodules=1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, calino, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      modules = [
        ({ pkgs, ... }: {
          environment.systemPackages = [ calino.packages.${pkgs.system}.default ];
        })
      ];
    };
  };
}
```

or try it without installing:

```sh
nix run 'git+https://github.com/haykh/calino-desktop?submodules=1'
```

on nvidia gpus, if the window stays blank, start it with `WEBKIT_DISABLE_DMABUF_RENDERER=1`.

## where your data lives

accounts, settings and cached calendars are stored by the webview under the app identifier `ski.malinov.calino`:

- windows: `%LOCALAPPDATA%\ski.malinov.calino`
- linux: `~/.local/share/ski.malinov.calino`

the portable windows build uses the same location, so it shares data with an installed copy.

# development

## prerequisites

- node.js 22+ and pnpm (`npm install -g pnpm`)
- rust via [rustup](https://rustup.rs)
- **windows:** visual studio build tools with the "desktop development with c++" workload
  ```powershell
  winget install Microsoft.VisualStudio.2022.BuildTools --override "--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
  winget install Rustlang.Rustup
  ```
- **linux (debian/ubuntu):**
  ```sh
  sudo apt install libwebkit2gtk-4.1-dev libayatana-appindicator3-dev librsvg2-dev patchelf build-essential
  ```

## setup

```sh
git clone --recurse-submodules https://github.com/haykh/calino-desktop
cd calino-desktop
pnpm install
```

already cloned without submodules? run `git submodule update --init`.

## run and build

```sh
pnpm tauri dev     # runs upstream's vite dev server inside the app window
pnpm tauri build   # installers end up in src-tauri/target/release/bundle/
```

`tauri build` builds the upstream web app first (`pnpm build:web`). on windows the portable executable is `src-tauri/target/release/Calino.exe`.

## how it works

| path | purpose |
|---|---|
| `upstream/` | the calino web app (git submodule), never modified here |
| `shim/fetch-bridge.js` | injected before the app loads. routes the app's cross-origin `fetch` calls through tauri's rust http client, so caldav/carddav works without cors and with webdav methods (`PROPFIND`, `REPORT`, ...) |
| `shim/patch-csp.mjs` | runs after the upstream build and allows tauri's ipc channel in the app's content security policy |
| `shim/titlebar.js` | windows 11 only: tints the native title bar with the active theme's colours (via `src-tauri/src/titlebar.rs`) |
| `src-tauri/` | the tauri shell: window config, http/notification plugins, permissions |
| `nix/package.nix`, `flake.nix` | nix package, built from source |
| `.github/workflows/build.yml` | builds windows + linux and drafts a github release |

the shim only relies on three things in upstream; if one of them changes, the build fails loudly rather than producing a broken app:

1. cross-origin requests go through the global `fetch`
2. `pnpm build` outputs to `dist/` with base path `/`
3. the csp meta tag in `index.html` contains a `connect-src` directive

## update upstream

```sh
git -C upstream fetch --tags
git -C upstream checkout <TAG>
pnpm tauri dev     # smoke test: add an account, sync, create an event
git commit -am "build upstream <TAG>"
```

then refresh the nix hash for upstream's dependencies (only needed when upstream's `pnpm-lock.yaml` changed). on a machine with nix:

1. set `hash = lib.fakeHash;` in `nix/package.nix`
2. run `nix build`. it fails with a hash mismatch
3. copy the `got: sha256-...` value into `hash`, then `nix build` again

## release

run the **build** workflow from the actions tab with the upstream tag as `upstream_ref`. it builds on windows and linux and creates a **draft** release `v<version>` with:

- `Calino_<version>_x64-setup.exe`, `Calino_<version>_x64_en-US.msi`, `Calino_<version>_x64-portable.exe`
- `Calino_<version>_amd64.AppImage`, `Calino_<version>_amd64.deb`, `Calino-<version>-1.x86_64.rpm`

review it and publish. to rebuild the same version, delete the old draft first.

notes:

- the `.msi` target rejects pre-release versions such as `0.44.0-beta.1`. drop it from `bundle.targets` in `src-tauri/tauri.conf.json` before building one of those.
- never change `identifier` in `tauri.conf.json`. it decides where user data is stored, so changing it makes existing installs start empty.
