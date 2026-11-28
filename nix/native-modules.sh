#!/usr/bin/env bash
# Compiles Hyper's native modules for Windows, x64 and arm64, with zig, not MSVC:
#   nix/native-modules.sh <node_modules> <Electron's include/node> <work dir>
#
# The modules use N-API, a C interface, which Electron's executable exports;
# node-gyp reaches it through an MSVC delay-load hook. Here they link against
# an import library naming Hyper.exe, made from the very headers they compile
# against. Built without debug info: a PDB's GUID would make every build
# differ. ConPTY only: node-pty's winpty parts aren't built.
#
# Both architectures go side by side in prebuilds/win32-<arch>/, where the
# modules look (node-pty's loader, native-reg's node-gyp-build; native-process-
# working-directory is taught to), so one node_modules serves both, as
# electron-builder's combined x64+arm64 installer needs.
set -euo pipefail
M=${1:?node_modules}
H=${2:?Electron headers (include/node)}
W=${3:?work dir}
mkdir -p "$W"

# N-API's functions, as Hyper.exe exports them.
{ echo "LIBRARY Hyper.exe"; echo "EXPORTS"
  cat "$H/js_native_api.h" "$H/node_api.h" | tr '\n' ' ' \
    | grep -oE 'NAPI_EXTERN[^;(]*\b(napi_[a-z0-9_]+|node_api_[a-z0-9_]+)\s*\(' \
    | grep -oE '(napi_[a-z0-9_]+|node_api_[a-z0-9_]+)\s*\($' | tr -d ' (' | LC_ALL=C sort -u; } > "$W/hyperexe.def"

# Sources written on Windows include <Windows.h> and <Shlwapi.h>; MinGW's
# headers are lower-case, and Linux file names are case-sensitive.
mkdir -p "$W/case-include"
for h in Windows Shlwapi; do printf '#include <%s.h>\n' "${h,,}" > "$W/case-include/$h.h"; done

# One node-addon-api for all: 7.1.1 (node-pty's, in the lockfile). The hoisted
# 3.2.1 casts -1 into an enum in a constant, which clang 21 rejects.
NAA="$M/node-pty/node_modules/node-addon-api"
grep -q '"version": "7\.' "$NAA/package.json"

# native-reg pastes string literals with ## (an MSVC extension); adjacent
# literals are the standard way.
chmod u+w "$M/native-reg/reg.cc"
sed -i 's/"N-API error from " ## #expr/"N-API error from " #expr/' "$M/native-reg/reg.cc"

# native-process-working-directory loads ./build/Release/… only: on Windows,
# from prebuilds/win32-<arch>/ instead.
NPWD="$M/native-process-working-directory/index.js"
chmod u+w "$NPWD"
grep -q "require('./build/Release/native-process-working-directory.node')" "$NPWD"
sed -i "s|require('./build/Release/native-process-working-directory.node')|require(process.platform === 'win32' ? './prebuilds/win32-' + process.arch + '/native-process-working-directory.node' : './build/Release/native-process-working-directory.node')|" "$NPWD"

# Ours only: no prebuilt binaries, no build/Release (it would win over prebuilds).
rm -rf "$M/node-pty/prebuilds" "$M/native-reg/prebuilds" \
  "$M/node-pty/build" "$M/native-reg/build" "$M/native-process-working-directory/build"

for arch in x64 arm64; do
  case $arch in
    x64) target=x86_64-windows-gnu machine=i386:x86-64 ;;
    arm64) target=aarch64-windows-gnu machine=arm64 ;;
  esac
  zig dlltool -m $machine -d "$W/hyperexe.def" -l "$W/libhyperexe-$arch.a"
  build() { # module, output, sources...
    local dir=$M/$1 out=$2; shift 2
    local srcs=(); for s in "$@"; do srcs+=("$dir/$s"); done
    local dest="$dir/prebuilds/win32-$arch"
    mkdir -p "$dest"
    zig c++ -w -g0 -s -target $target -shared -O2 -std=c++17 \
      -I"$W/case-include" -I"$H" -I"$NAA" \
      -DBUILDING_NODE_EXTENSION -DUNICODE -D_UNICODE -DWIN32 -D_WINDOWS -DNAPI_CPP_EXCEPTIONS \
      -o "$dest/$out" "${srcs[@]}" -L"$W" -lhyperexe-$arch -lshlwapi
    rm -f "$dest/"*.lib "$dest/"*.pdb
  }
  build node-pty conpty.node src/win/conpty.cc src/win/path_util.cc
  build node-pty conpty_console_list.node src/win/conpty_console_list.cc
  build native-process-working-directory native-process-working-directory.node src/win32.cc
  build native-reg node.napi.node reg.cc
done
ls -l "$M"/{node-pty,native-reg,native-process-working-directory}/prebuilds/win32-*
