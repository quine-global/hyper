#!/usr/bin/env bash
# Hyper's Windows app (win-unpacked, x64), built on Linux: the recipe the Nix
# build will follow (quine-global/charter, M4). Not yet in Nix: it fetches
# from the network. Run as (pnpm 10 is marked insecure in nixpkgs):
#   REV=<commit> W=/tmp/hyper-m4 NIXPKGS_ALLOW_INSECURE=1 nix shell --impure \
#     nixpkgs#nodejs_22 nixpkgs#pnpm_10 nixpkgs#zig_0_16 nixpkgs#python3 nixpkgs#curl \
#     -c bash nix/build-win-unpacked.sh
#
# At 7584f351, on two machines with the same W, all 319 files came out
# byte-identical; that Hyper.exe started on Windows and opened a shell
# through ConPTY. Native modules are built with zig, not MSVC: N-API is a C
# interface, linked here against an import library naming Hyper.exe, which
# exports it. ConPTY only (no winpty); no custom V8 snapshot.
set -euo pipefail
REV=${REV:?commit}
W=${W:?work dir}
ELECTRON=38.6.0
rm -rf "$W" && mkdir -p "$W" && cd "$W"
curl -fsSL "https://forge.in.quineglobal.com/quine-global/hyper/archive/$REV.tar.gz" | tar -xz
cd hyper
export CI=1 HUSKY=0 ELECTRON_SKIP_BINARY_DOWNLOAD=1 npm_config_ignore_scripts=true

echo "### root deps"
pnpm install --frozen-lockfile --ignore-scripts --reporter=silent

echo "### app files into target/ (postinstall: webpack --config-name hyper-app)"
pnpm exec webpack --config-name hyper-app >/dev/null

echo "### app deps in target/ (instead of electron-builder install-app-deps)"
(cd target && pnpm install --frozen-lockfile --ignore-scripts --reporter=silent)

echo "### Electron headers"
mkdir -p "$W/headers"
curl -fsSL "https://electronjs.org/headers/v$ELECTRON/node-v$ELECTRON-headers.tar.gz" | tar -xz -C "$W/headers"
H="$W/headers/node_headers/include/node"
[ -f "$H/node_api.h" ] || H=$(dirname "$(find "$W/headers" -name node_api.h | head -1)")

echo "### native modules with zig"
bash nix/native-modules.sh target/node_modules "$H" "$W/native"

echo "### rest of postinstall: modules into app/, schema"
cp -a target/node_modules app/
pnpm run generate-schema >/dev/null

echo "### build"
pnpm run build >/dev/null

echo "### electron-builder --win --x64 --dir"
pnpm exec electron-builder --win --x64 --dir -p never -c.npmRebuild=false 2>&1 | tail -15

echo "### result"
cd dist/win-unpacked
find . -type f | LC_ALL=C sort | xargs sha256sum > "$W/win-unpacked.sha256"
wc -l < "$W/win-unpacked.sha256"
sha256sum "$W/win-unpacked.sha256"
