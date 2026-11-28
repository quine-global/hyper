# Reproducible Windows builds

Hyper for Windows can be built on Linux with Nix, so that anyone building the
same commit gets the same bytes, and can check a release against their own
build (quine-global/charter, M4):

```
nix build .#windows
```

gives `result/Hyper-<version>.exe`, one installer for x64 and arm64 as
releases are, and `result/SHA256SUMS`; and the unpacked apps
(`win-unpacked`, `win-arm64-unpacked`) with a hash for each of their files
(`win-unpacked.sha256`, `win-arm64-unpacked.sha256`).

On an x86_64-linux machine with Nix (or WSL2 on Windows, untested yet). To
check a build, build it again (`nix build .#windows --rebuild`) or on
another machine, and compare. Build from a commit
(`nix build github:quine-global/hyper/<commit>#windows`) rather than from a
copy of a working tree: with a `path:` flake, any stray file (a `result` link,
macOS `._*` files) changes the source.

For 4.0.0-q-canary.25, two machines and a rebuild gave the same x64+arm64
installer, which installs, runs and uninstalls on Windows x64 (arm64 is
built the same way, but untested on an arm64 machine). **Releases don't use
it yet**: they're still built by CI on Windows (`.forgejo/workflows/ci.yml`).

## What's pinned

- nixpkgs, by `flake.lock`: Node 22, zig, NSIS 3.12 and 7-Zip (built from
  source).
- pnpm, exactly as `package.json`'s `packageManager` says (version and sha512).
- Both lockfiles' dependencies, as fixed-output fetches (`rootDeps`,
  `appDeps`: their hashes change when a lockfile does; build once with
  `lib.fakeHash` to get the new one).
- Prebuilt, by hash: Electron's Windows zips (x64, arm64) and headers (from
  Electron's SHASUMS256), and electron-builder's NSIS plugins and
  `elevate.exe` (from the checksums in its code).

## How it differs from the CI build

- **Native modules** are compiled with zig, not MSVC (`nix/native-modules.sh`):
  N-API is a C interface, and the modules link against an import library
  naming `Hyper.exe`, which exports it. That needs case aliases for
  `<Windows.h>` and `<Shlwapi.h>`, node-addon-api 7.1.1 for every module (3.2.1
  doesn't compile with clang 21), and a one-character fix to native-reg (`##`
  between string literals is MSVC-only). Built without debug info: a PDB's
  GUID would change every build. Both architectures' modules go side by side
  in each module's `prebuilds/win32-<arch>/` (where node-pty and native-reg
  look; native-process-working-directory is taught to), so one
  `node_modules` serves electron-builder's combined installer; each app
  carries the other architecture's modules too (about 1.5 MB).
- **ConPTY only**: node-pty's winpty parts (for Windows before 10 1809) aren't
  built.
- **No custom V8 snapshot**: Electron's own is used (`lib/v8-snapshot-util.ts`
  works without one); startup is somewhat slower.
- **Unsigned.** Signing would be a separate step that keeps the unsigned bytes
  checkable (a detached signature).
- electron-builder is patched in the build (`flake.nix`, each with
  `--replace-fail`, so a changed upstream fails loudly). Each is a change to
  propose upstream:
  - the uninstaller is read out of the intermediate installer
    (`UninstallerReader`, already used on macOS) instead of running it under
    Wine;
  - the NSIS script header's parts are added in a fixed order (they were
    appended as parallel tasks finished, which renumbered the dialogs);
  - a fixed temporary folder name (it reaches the NSIS script).
- `makensis` runs with `SetDateSave off`: NSIS would store the modification
  times of the files electron-builder makes during the build.
- `bin/after-pack.js` removes Electron's `default_app.asar` and `version` when
  present: electron-builder leaves them for a given Electron zip
  (`electronDist`), and removes them itself when it downloads Electron.

`nix/build-win-unpacked.sh` is the same recipe without Nix (it fetches from
the network as it goes), for trying changes quickly.
