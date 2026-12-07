#!/bin/bash
# Builds Hyper's Flatpak (flatpak/) from this checkout and uploads it as a
# bundle to s3://<bucket>/flatpak/incoming/, where quine-global/flatpak-repo's
# publish workflow picks it up, signs it into Quine's Flatpak repo
# (flatpak.quineglobal.com) and uploads that, within about 10 minutes.
# The same scheme as quine-global/quple's .forgejo/flatpak-*.sh.
#
# Run by .forgejo/workflows/flatpak.yml on runner-x86-linux (host mode), in
# two containers:
# 1. node:22-bookworm, as CI's Linux build: `bin/ci/build.sh linux-dir`
#    makes dist/linux-unpacked;
# 2. Fedora, privileged (flatpak-builder needs bubblewrap): wraps it with
#    flatpak/com.quineglobal.hyper.yml and uploads the bundle
#    (flatpak-build-in-container.sh).
# The Flatpak SDKs and the build cache live under /var/cache/quine-flatpak/
# (the SDKs shared with other apps' builds), so the next run doesn't
# download them again.
#
# Environment: MINIO_ENDPOINT, MINIO_BUCKET, MINIO_ACCESS_KEY,
# MINIO_SECRET_KEY; GITHUB_SHA (the commit, for the bundle's name);
# GITHUB_REF (a release tag must match the version, as in CI).
# To try it without uploading, set INCOMING to a local directory instead
# (no MINIO_* needed): the bundle lands there.
set -euo pipefail

if [ -z "${INCOMING:-}" ]; then
  : "${MINIO_ACCESS_KEY:?}" "${MINIO_SECRET_KEY:?}" "${MINIO_ENDPOINT:?}" "${MINIO_BUCKET:?}"
  INCOMING="store:$MINIO_BUCKET/flatpak/incoming"
  out=()
else
  mkdir -p "$INCOMING"
  out=(-v "$INCOMING":/out)
  INCOMING=/out
fi

podman run --rm -e GITHUB_REF -v "$PWD:/w" -w /w docker.io/library/node:22-bookworm \
  bin/ci/build.sh linux-dir

cache=/var/cache/quine-flatpak
mkdir -p "$cache/sdk" "$cache/hyper"

exec podman run --rm --privileged \
  -v "$PWD":/src:ro \
  -v "$cache/sdk":/var/lib/flatpak \
  -v "$cache/hyper":/cache \
  ${out[@]+"${out[@]}"} \
  -e COMMIT="${GITHUB_SHA:-unknown}" \
  -e INCOMING="$INCOMING" \
  -e RCLONE_CONFIG_STORE_TYPE=s3 \
  -e RCLONE_CONFIG_STORE_PROVIDER=Minio \
  -e RCLONE_CONFIG_STORE_ENDPOINT="${MINIO_ENDPOINT:-}" \
  -e RCLONE_CONFIG_STORE_ACCESS_KEY_ID="${MINIO_ACCESS_KEY:-}" \
  -e RCLONE_CONFIG_STORE_SECRET_ACCESS_KEY="${MINIO_SECRET_KEY:-}" \
  quay.io/fedora/fedora:latest \
  bash /src/.forgejo/flatpak-build-in-container.sh
