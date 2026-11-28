#!/usr/bin/env bash
# Compiles Hyper's native modules for Windows x64 with zig, not MSVC:
#   nix/native-modules.sh <node_modules> <Electron's include/node> <work dir>
#
# The modules use N-API, a C interface, which Electron's executable exports;
# node-gyp reaches it through an MSVC delay-load hook. Here they link against
# an import library naming Hyper.exe, made from the very headers they compile
# against. Built without debug info: a PDB's GUID would make every build
# differ. ConPTY only: node-pty's winpty parts aren't built.
set -euo pipefail
M=${1:?node_modules}
H=${2:?Electron headers (include/node)}
W=${3:?work dir}
mkdir -p "$W"

# Import library for N-API, from Hyper.exe.
{ echo "LIBRARY Hyper.exe"; echo "EXPORTS"
  cat "$H/js_native_api.h" "$H/node_api.h" | tr '\n' ' ' \
    | grep -oE 'NAPI_EXTERN[^;(]*\b(napi_[a-z0-9_]+|node_api_[a-z0-9_]+)\s*\(' \
    | grep -oE '(napi_[a-z0-9_]+|node_api_[a-z0-9_]+)\s*\($' | tr -d ' (' | LC_ALL=C sort -u; } > "$W/hyperexe.def"
zig dlltool -m i386:x86-64 -d "$W/hyperexe.def" -l "$W/libhyperexe.a"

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

build() { # module, output, sources...
  local dir=$M/$1 out=$2; shift 2
  local srcs=(); for s in "$@"; do srcs+=("$dir/$s"); done
  mkdir -p "$dir/build/Release"
  zig c++ -w -g0 -s -target x86_64-windows-gnu -shared -O2 -std=c++17 \
    -I"$W/case-include" -I"$H" -I"$NAA" \
    -DBUILDING_NODE_EXTENSION -DUNICODE -D_UNICODE -DWIN32 -D_WINDOWS -DNAPI_CPP_EXCEPTIONS \
    -o "$dir/build/Release/$out" "${srcs[@]}" -L"$W" -lhyperexe -lshlwapi
  rm -f "$dir/build/Release/"*.lib "$dir/build/Release/"*.pdb
}
build node-pty conpty.node src/win/conpty.cc src/win/path_util.cc
build node-pty conpty_console_list.node src/win/conpty_console_list.cc
build native-process-working-directory native-process-working-directory.node src/win32.cc
build native-reg reg.node reg.cc

# Ours only: no prebuilt binaries.
rm -rf "$M/node-pty/prebuilds" "$M/native-reg/prebuilds"
ls -l "$M"/node-pty/build/Release "$M"/native-reg/build/Release "$M"/native-process-working-directory/build/Release
