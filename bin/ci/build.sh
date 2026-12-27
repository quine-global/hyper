#!/usr/bin/env bash
# Builds Chatty in CI (.github/workflows): installs, tests, packages into dist/.
#   bin/ci/build.sh check   lint, unit tests and the production build; no packages
#   bin/ci/build.sh linux   Linux x64: deb, rpm, AppImage, pacman (in node:22-bookworm)
#   bin/ci/build.sh mac     macOS x64 and arm64: dmg and zip
#   bin/ci/build.sh win     Windows: one NSIS installer for x64 and arm64 (run with
#                           Git's bash)
set -euo pipefail
PLATFORM=${1:?usage: build.sh check|linux|mac|win}
cd "$(dirname "$0")/../.."

# pnpm, at package.json's packageManager version, in the job's own directory:
# on the Mac runner (host mode) nothing goes into the account's own PATH.
TMP_DIR=${RUNNER_TEMP:-/tmp}
# On Windows, Git's bash wants /c/… paths (PATH is colon-separated).
command -v cygpath >/dev/null && TMP_DIR=$(cygpath -u "$TMP_DIR")
BIN="$TMP_DIR/chatty-bin"
mkdir -p "$BIN"
corepack enable --install-directory "$BIN"
export PATH="$BIN:$PATH"
export COREPACK_ENABLE_DOWNLOAD_PROMPT=0

case "$PLATFORM" in
  check)
    git config --global --add safe.directory "$PWD"
    ;;
  linux)
    apt-get update -qq
    # rpm: rpmbuild; libarchive-tools: bsdtar, for pacman packages.
    apt-get install -y -qq rpm libarchive-tools >/dev/null
    # The checkout belongs to another uid than the container's root.
    git config --global --add safe.directory "$PWD"
    ;;
  mac)
    # node-gyp wants setuptools; a venv keeps it out of the runner's Python.
    python3 -m venv "$TMP_DIR/chatty-venv"
    "$TMP_DIR/chatty-venv/bin/pip" install -q setuptools packaging
    export PATH="$TMP_DIR/chatty-venv/bin:$PATH"
    ;;
  win)
    # The runner has Python and the VS 2022 Build Tools (C++ workload, with
    # Spectre-mitigated libraries and the ARM64 tools); node-gyp finds them.
    ;;
  *) echo "unknown platform $PLATFORM" >&2; exit 1 ;;
esac

# A release (TAG, set by .github/workflows/release.yml) must match the version it builds.
if [[ "${TAG:-}" == v* ]]; then
  for f in package.json app/package.json; do
    grep -q "\"version\": \"${TAG#v}\"" "$f" || { echo "$TAG doesn't match $f's version" >&2; exit 1; }
  done
fi

pnpm install --frozen-lockfile
# Lint once, on Linux: Git for Windows checks out with CRLF line endings,
# which the linter would flag everywhere.
case "$PLATFORM" in check|linux) pnpm run lint:ci ;; esac
pnpm run test
pnpm run build

case "$PLATFORM" in
  check)
    exit 0
    ;;
  linux)
    pnpm exec electron-builder -p never --linux deb rpm AppImage pacman --x64
    ;;
  mac)
    # Ad-hoc signed ("-"), never with whatever identity the runner's keychain
    # holds: there is no Developer ID here, so Gatekeeper asks on first open.
    CSC_IDENTITY_AUTO_DISCOVERY=false pnpm exec electron-builder -p never --mac -c.mac.identity=-
    ;;
  win)
    # Unsigned (no Windows certificate here): SmartScreen warns on first run.
    CSC_IDENTITY_AUTO_DISCOVERY=false pnpm exec electron-builder -p never --win
    ;;
esac
ls -la dist
