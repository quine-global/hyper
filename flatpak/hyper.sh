#!/bin/sh
# Starts Hyper in the Flatpak (com.quineglobal.hyper.yml): through zypak,
# so Chromium's sandbox works inside Flatpak's, and on Wayland when there
# is one (X11 otherwise). It runs hyper.bin, the Electron binary itself:
# the build's `hyper` beside it is bin/cp-snapshot.js's loader script,
# which turns the sandbox off (--no-sandbox) for the deb, rpm and AppImage.
export TMPDIR="$XDG_RUNTIME_DIR/app/$FLATPAK_ID"
exec zypak-wrapper /app/hyper/hyper.bin --ozone-platform-hint=auto "$@"
