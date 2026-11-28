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
LIB="$W/napi"; mkdir -p "$LIB"
{ echo "LIBRARY Hyper.exe"; echo "EXPORTS"
  cat "$H/js_native_api.h" "$H/node_api.h" | tr '\n' ' ' \
    | grep -oE 'NAPI_EXTERN[^;(]*\b(napi_[a-z0-9_]+|node_api_[a-z0-9_]+)\s*\(' \
    | grep -oE '(napi_[a-z0-9_]+|node_api_[a-z0-9_]+)\s*\($' | tr -d ' (' | LC_ALL=C sort -u; } > "$LIB/hyperexe.def"
zig dlltool -m i386:x86-64 -d "$LIB/hyperexe.def" -l "$LIB/libhyperexe.a"
# Sources written on Windows include <Windows.h> and <Shlwapi.h>; MinGW's
# headers are lower-case, and Linux file names aren't case-insensitive.
CASE="$W/case-include"; mkdir -p "$CASE"
for h in Windows Shlwapi; do printf '#include <%s.h>\n' "${h,,}" > "$CASE/$h.h"; done
# One node-addon-api for all: 7.1.1 (node-pty's, in the lockfile). The hoisted
# 3.2.1 casts -1 into an enum in a constant, which clang 21 rejects.
NAA=$(node -p "require('path').dirname(require.resolve('node-addon-api/package.json',{paths:['target/node_modules/node-pty']}))")
grep -q '"version": "7\.' "$NAA/package.json"
# native-reg pastes string literals with ## (an MSVC extension); adjacent
# literals are the standard way.
sed -i 's/"N-API error from " ## #expr/"N-API error from " #expr/' target/node_modules/native-reg/reg.cc
build() { # module dir, output, sources..., then -- extra flags
  local dir=$1 out=$2; shift 2
  local srcs=() flags=()
  while [ $# -gt 0 ] && [ "$1" != -- ]; do srcs+=("$dir/$1"); shift; done
  [ "${1:-}" = -- ] && shift && flags=("$@")
  mkdir -p "$dir/build/Release"
  zig c++ -w -g0 -s -target x86_64-windows-gnu -shared -O2 -std=c++17 \
    -I"$CASE" -I"$H" -I"$NAA" -DBUILDING_NODE_EXTENSION -DUNICODE -D_UNICODE -DWIN32 -D_WINDOWS \
    "${flags[@]}" -o "$dir/build/Release/$out" "${srcs[@]}" -L"$LIB" -lhyperexe
}
M=target/node_modules
build $M/node-pty conpty.node src/win/conpty.cc src/win/path_util.cc -- -DNAPI_CPP_EXCEPTIONS -lshlwapi
build $M/node-pty conpty_console_list.node src/win/conpty_console_list.cc -- -DNAPI_CPP_EXCEPTIONS
build $M/native-process-working-directory native-process-working-directory.node src/win32.cc -- -DNAPI_CPP_EXCEPTIONS
build $M/native-reg reg.node reg.cc -- -DNAPI_CPP_EXCEPTIONS
# zig also writes debug symbols and import libraries: not needed at run time.
rm -f $M/node-pty/build/Release/*.{pdb,lib} $M/native-reg/build/Release/*.{pdb,lib} \
  $M/native-process-working-directory/build/Release/*.{pdb,lib}
# Ours only: no prebuilt binaries.
rm -rf $M/node-pty/prebuilds $M/native-reg/prebuilds
ls -la $M/node-pty/build/Release $M/native-reg/build/Release $M/native-process-working-directory/build/Release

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
