// electron-builder's afterPack: the V8 snapshots (all platforms).
const fs = require('fs');
const path = require('path');
const cpSnapshot = require('./cp-snapshot');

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

  // Chatty without its built-in plugins is not Chatty: fail the build rather
  // than ship it (bin/fetch-builtin-plugins.js puts them in place).
  const resources =
    context.electronPlatformName === 'darwin'
      ? path.join(context.appOutDir, `${context.packager.appInfo.productFilename}.app`, 'Contents', 'Resources')
      : path.join(context.appOutDir, 'resources');
  for (const {name} of require('../builtin-plugins.json')) {
    if (!fs.existsSync(path.join(resources, 'builtin-plugins', name, 'package.json'))) {
      throw new Error(`after-pack: built-in plugin ${name} is missing from the app; run "pnpm run builtin-plugins"`);
    }
  }
};
