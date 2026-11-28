// electron-builder's afterPack: the V8 snapshots (all platforms), then
// Sparkle (macOS).
const fs = require('fs');
const path = require('path');
const cpSnapshot = require('./cp-snapshot');
const embedSparkle = require('./embed-sparkle');

exports.default = async (context) => {
  // electron-builder drops Electron's default app and version file when it
  // downloads Electron itself, but not from a given electronDist zip, as
  // the reproducible build uses (flake.nix): the same files either way.
  if (context.electronPlatformName !== 'darwin') {
    for (const file of ['resources/default_app.asar', 'version']) {
      fs.rmSync(path.join(context.appOutDir, file), {force: true});
    }
  }
  await cpSnapshot.default(context);
  await embedSparkle.default(context);
};
