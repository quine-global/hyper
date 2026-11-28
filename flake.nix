{
  # Hyper for Windows, built reproducibly on Linux (quine-global/charter, M4):
  #   nix build .#win-unpacked        # x86_64-linux builders
  # gives result/win-unpacked (Hyper.exe and everything beside it) and
  # result/files.sha256, a hash for every file; anyone building the same
  # commit should get the same.
  #
  # Every input is pinned: nixpkgs by flake.lock; pnpm by package.json's
  # packageManager hash; both lockfiles' dependencies as fixed-output
  # fetches; Electron's Windows zip and headers by Electron's SHASUMS256.
  # Native modules are compiled with zig, not MSVC (see nix/native-modules.sh).
  # ConPTY only (no winpty), and no custom V8 snapshot, for now.
  description = "Hyper, a terminal built on web technologies";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      inherit (pkgs) lib;
      pkgJson = lib.importJSON ./package.json;
      electronVersion = pkgJson.devDependencies.electron;

      # pnpm exactly as package.json pins it.
      pm = builtins.match "pnpm@([^+]+)\\+sha512\\.([0-9a-f]+)" pkgJson.packageManager;
      pnpm = pkgs.pnpm_10.overrideAttrs (_: {
        version = builtins.elemAt pm 0;
        src = pkgs.fetchurl {
          url = "https://registry.npmjs.org/pnpm/-/pnpm-${builtins.elemAt pm 0}.tgz";
          sha512 = builtins.elemAt pm 1;
        };
      });
      nodejs = pkgs.nodejs_22;

      deps = name: root: files: hash: pkgs.fetchPnpmDeps {
        pname = "hyper-${name}";
        version = pkgJson.version;
        src = lib.fileset.toSource { inherit root; fileset = lib.fileset.unions files; };
        inherit pnpm hash;
        fetcherVersion = 4;
      };
      rootDeps = deps "root" ./. [ ./package.json ./pnpm-lock.yaml ./pnpm-workspace.yaml ./.npmrc ]
        "sha256-ujrqWvGRQKUa6BeCaI2zOSiF3GGDqkEh001/Ue2VyU0=";
      appDeps = deps "app" ./app [ ./app/package.json ./app/pnpm-lock.yaml ./app/pnpm-workspace.yaml ./app/.npmrc ]
        "sha256-lyRBvU+uIHsivHLQiyWhHLAyKCUXof/yGKzzo/m5xJs=";

      # From https://github.com/electron/electron/releases/download/v38.6.0/SHASUMS256.txt
      # and https://electronjs.org/headers/v38.6.0/SHASUMS256.txt.
      electronZip = pkgs.fetchurl {
        url = "https://github.com/electron/electron/releases/download/v${electronVersion}/electron-v${electronVersion}-win32-x64.zip";
        sha256 = "ab242952033b9c3f1409b0ac6abab5fc0ae1fdf32648e4048d4b642f9a750dc1";
      };
      electronHeaders = pkgs.fetchurl {
        url = "https://electronjs.org/headers/v${electronVersion}/node-v${electronVersion}-headers.tar.gz";
        sha256 = "a146c45fa854faf704b8605b08ee357afed58653907b129a8088c5b6cc35a379";
      };
    in
    {
      packages.${system} = rec {
        win-unpacked = pkgs.stdenv.mkDerivation {
          pname = "hyper-win-unpacked";
          version = pkgJson.version;
          src = self;
          pnpmDeps = rootDeps;
          nativeBuildInputs = [ nodejs pnpm pkgs.pnpmConfigHook pkgs.zig_0_16 pkgs.python3 pkgs.zstd pkgs.sqlite ];
          env = {
            CI = "1";
            HUSKY = "0";
            ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
          };
          buildPhase = ''
            runHook preBuild
            export ZIG_GLOBAL_CACHE_DIR=$TMPDIR/zig-global ZIG_LOCAL_CACHE_DIR=$TMPDIR/zig-local

            # The app's files into target/ (part of postinstall).
            pnpm exec webpack --config-name hyper-app

            # The app's own dependencies, from app/pnpm-lock.yaml (instead of
            # electron-builder install-app-deps). Not with pnpmConfigHook: it
            # patches shebangs to /nix/store paths, and these ship to Windows.
            appStore=$(mktemp -d)
            tar --zstd -xf ${appDeps}/pnpm-store.tar.zst -C "$appStore"
            chmod -R +w "$appStore"
            if [ -f "$appStore/v11/index.db.sql" ]; then
              sqlite3 "$appStore/v11/index.db" < "$appStore/v11/index.db.sql"
            fi
            (cd target && pnpm install --offline --ignore-scripts --frozen-lockfile \
              --store-dir "$appStore" --config.package-import-method=clone-or-copy)

            # Native modules for Windows, with zig.
            mkdir -p $TMPDIR/headers && tar -xzf ${electronHeaders} -C $TMPDIR/headers
            bash nix/native-modules.sh target/node_modules $TMPDIR/headers/node_headers/include/node $TMPDIR/native

            # The rest of postinstall, then the build.
            cp -a target/node_modules app/
            pnpm run generate-schema
            pnpm run build

            pnpm exec electron-builder --win --x64 --dir -p never \
              -c.npmRebuild=false -c.electronDist=${electronZip}
            runHook postBuild
          '';
          installPhase = ''
            mkdir -p $out
            cp -a dist/win-unpacked $out/
            (cd $out/win-unpacked && find . -type f | LC_ALL=C sort | xargs sha256sum) > $out/files.sha256
          '';
          dontFixup = true; # Windows binaries: nothing for Linux tools to patch or strip
        };
        default = win-unpacked;
      };
    };
}
