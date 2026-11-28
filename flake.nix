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
      # electron-builder's NSIS plugins (prebuilt DLLs), pinned in its code
      # (app-builder-lib/out/targets/nsis/nsisUtil.js).
      nsisResources = pkgs.fetchurl {
        url = "https://github.com/electron-userland/electron-builder-binaries/releases/download/nsis-resources-3.4.1/nsis-resources-3.4.1.7z";
        sha256 = "593a9a92ef958321293ac6a2ee61e64bf1bd543142a5bd6b3d310709cc924103";
      };
      # NSIS built from source, laid out as electron-builder expects of
      # ELECTRON_BUILDER_NSIS_DIR: linux/makensis, with Stubs, Plugins and
      # Include beside it.
      # electron-builder's own NSIS bundle, pinned in the same file: only for
      # elevate.exe (prebuilt), which its installers use to ask for admin rights.
      nsisBundle = pkgs.fetchurl {
        url = "https://github.com/electron-userland/electron-builder-binaries/releases/download/nsis-3.0.4.1/nsis-3.0.4.1.7z";
        sha256 = "9877df902530f96357d13a7a31ae2b9df67f48b11ffc9a1700a7c961574ec5fa";
      };
      nsisDir = pkgs.runCommand "nsis-for-electron-builder" { nativeBuildInputs = [ pkgs.p7zip ]; } ''
        mkdir -p $out/linux
        ln -s ${pkgs.nsis}/share/nsis/* $out/
        # NSIS stores each packaged file's modification time unless told not
        # to; electron-builder makes some of them (the app archive, the
        # uninstaller) during the build. SetDateSave off, before its script.
        cat > $out/linux/makensis <<EOF
        #!${pkgs.runtimeShell}
        exec ${pkgs.nsis}/bin/makensis "-XSetDateSave off" "\$@"
        EOF
        chmod +x $out/linux/makensis
        7za e -o$out ${nsisBundle} elevate.exe -r >/dev/null
        test -f $out/elevate.exe
      '';
      # The repository without the flake itself, so editing it doesn't rebuild the app.
      src = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.difference ./. (lib.fileset.unions [ ./flake.nix ./flake.lock ]);
      };
    in
    {
      packages.${system} = rec {
        win-unpacked = pkgs.stdenv.mkDerivation {
          pname = "hyper-win-unpacked";
          version = pkgJson.version;
          inherit src;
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

        # The NSIS installer (x64 only for now), made from win-unpacked above.
        installer = pkgs.stdenv.mkDerivation {
          pname = "hyper-win-installer";
          version = pkgJson.version;
          inherit src;
          pnpmDeps = rootDeps;
          nativeBuildInputs = [ nodejs pnpm pkgs.pnpmConfigHook pkgs.p7zip ];
          env = {
            CI = "1";
            HUSKY = "0";
            ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
            ELECTRON_BUILDER_NSIS_DIR = "${nsisDir}";
            # 7-Zip built from source, instead of electron-builder downloading its own.
            ELECTRON_BUILDER_7ZIP_PATH = "${pkgs.p7zip}/bin/7za";

          };
          buildPhase = ''
            runHook preBuild
            # The app's manifest into target/, where electron-builder reads it.
            pnpm exec webpack --config-name hyper-app

            # electron-builder makes the uninstaller by running an installer
            # under Wine on Linux; on macOS it reads it out of that installer
            # (UninstallerReader) instead. That works anywhere: use it here too.
            # (An upstream change to propose: the reader on every non-Windows host.)
            t=node_modules/app-builder-lib/out/targets/nsis/NsisTarget.js
            chmod u+w $t
            substituteInPlace $t \
              --replace-fail 'if ((0, macosVersion_1.isMacOsCatalina)()) {' 'if (process.platform !== "win32") {' \
              --replace-fail 'taskManager.addTask((0, nsisLang_1.addCustomMessageFileInclude)("messages.yml", packager, scriptGenerator, langConfigurator));' \
                             'taskManager.add(() => (0, nsisLang_1.addCustomMessageFileInclude)("messages.yml", packager, scriptGenerator, langConfigurator));' \
              --replace-fail 'taskManager.addTask((0, nsisLang_1.addCustomMessageFileInclude)("assistedMessages.yml", packager, scriptGenerator, langConfigurator));' \
                             'taskManager.add(() => (0, nsisLang_1.addCustomMessageFileInclude)("assistedMessages.yml", packager, scriptGenerator, langConfigurator));' \
              --replace-fail 'const taskManager = new builder_util_1.AsyncTaskManager(packager.info.cancellationToken);' \
                             'const taskManager = { tasks: [], add(f) { this.tasks.push(f); }, async awaitTasks() { for (const t of this.tasks) await t(); } };'
            # The script header's parts used to be added in parallel, each
            # appended when done: their order (and so the dialogs' numbering in
            # the installer) changed from build to build. One at a time, in
            # order, here. (Also to propose upstream.)

            # temp-file names electron-builder's temporary folder at random
            # (mkdtemp), and that name reaches the NSIS script: a fixed one here,
            # where nothing else shares the folder.
            n=0
            for f in $(find node_modules -path '*/temp-file/out/main.js'); do
              chmod u+w $f
              substituteInPlace $f --replace-fail \
                'fs_extra_1.mkdtemp(path.join(systemTmpDir, "t-"))' \
                'fs_extra_1.mkdir(path.join(systemTmpDir, "t-build"), { recursive: true }).then(() => path.join(systemTmpDir, "t-build"))'
              n=$((n + 1))
            done
            [ $n -gt 0 ]

            mkdir -p $TMPDIR/nsis-resources
            7za x -o$TMPDIR/nsis-resources ${nsisResources} >/dev/null
            export ELECTRON_BUILDER_NSIS_RESOURCES_DIR=$TMPDIR/nsis-resources

            # The installer archives files with their times: make them fixed.
            cp -r ${win-unpacked}/win-unpacked $TMPDIR/app
            chmod -R u+w $TMPDIR/app
            find $TMPDIR/app -exec touch -h -d @$SOURCE_DATE_EPOCH {} +

            # Unsigned: no certificate here, and electron-builder would fetch its
            # signing tools. Authenticode signing is a separate, later step.
            pnpm exec electron-builder --win nsis --x64 --prepackaged $TMPDIR/app -p never \
              -c.npmRebuild=false -c.win.signExecutable=false \
              -c.nsis.warningsAsErrors=false # NSIS 3.12's Korean strings lack one; it falls back to English
            runHook postBuild
          '';
          installPhase = ''
            mkdir -p $out
            cp dist/*.exe $out/
            (cd $out && sha256sum *.exe) > $out/SHA256SUMS
          '';
          dontFixup = true;
        };
        default = win-unpacked;
      };
    };
}
