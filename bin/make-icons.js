// Renders assets/logo.svg into every icon the app and its installers use:
//   build/icon.icns, build/icon.ico, build/icons/<size>x<size>.png (Linux),
//   app/static/icon.png and icon96x96.png, assets/logo.png (README).
// Run with Electron, which does the rasterizing:  pnpm run icons
const fs = require('fs');
const path = require('path');

const {app, BrowserWindow} = require('electron');

const root = path.resolve(__dirname, '..');
const svg = fs.readFileSync(path.join(root, 'assets', 'logo.svg'), 'utf8');

// The macOS tile has a margin around it; Windows and Linux icons fill the square.
const full = svg.replace('viewBox="0 0 1024 1024"', 'viewBox="100 100 824 824"');

// One capture at full size per drawing; the smaller sizes are scaled from it.
const capture = async (source) => {
  const win = new BrowserWindow({
    width: 1024,
    height: 1024,
    show: false,
    frame: false,
    transparent: true,
    useContentSize: true,
    webPreferences: {offscreen: true}
  });
  const file = path.join(app.getPath('temp'), `chatty-logo-${process.pid}.html`);
  fs.writeFileSync(file, `<html><body style="margin:0;background:transparent;overflow:hidden">${source}</body></html>`);
  await win.loadFile(file);
  // Let the first frame paint before capturing it.
  await new Promise((resolve) => setTimeout(resolve, 300));
  const image = await win.webContents.capturePage();
  win.destroy();
  fs.rmSync(file, {force: true});
  return (size) => image.resize({width: size, height: size, quality: 'best'}).toPNG();
};

const icns = (entries) => {
  const chunks = entries.map(([type, png]) => {
    const header = Buffer.alloc(8);
    header.write(type, 0, 'ascii');
    header.writeUInt32BE(png.length + 8, 4);
    return Buffer.concat([header, png]);
  });
  const body = Buffer.concat(chunks);
  const header = Buffer.alloc(8);
  header.write('icns', 0, 'ascii');
  header.writeUInt32BE(body.length + 8, 4);
  return Buffer.concat([header, body]);
};

const ico = (entries) => {
  const header = Buffer.alloc(6);
  header.writeUInt16LE(1, 2);
  header.writeUInt16LE(entries.length, 4);
  let offset = 6 + 16 * entries.length;
  const dir = entries.map(([size, png]) => {
    const entry = Buffer.alloc(16);
    entry.writeUInt8(size >= 256 ? 0 : size, 0);
    entry.writeUInt8(size >= 256 ? 0 : size, 1);
    entry.writeUInt16LE(1, 4);
    entry.writeUInt16LE(32, 6);
    entry.writeUInt32LE(png.length, 8);
    entry.writeUInt32LE(offset, 12);
    offset += png.length;
    return entry;
  });
  return Buffer.concat([header, ...dir, ...entries.map(([, png]) => png)]);
};

app.disableHardwareAcceleration();
// Each drawing has a window of its own; closing one must not quit the app.
app.on('window-all-closed', () => {});
app.whenReady().then(async () => {
  try {
    const write = (file, data) => {
      const target = path.join(root, file);
      fs.mkdirSync(path.dirname(target), {recursive: true});
      fs.writeFileSync(target, data);
      console.log(file);
    };

    const tile = await capture(svg);
    const mac = {};
    for (const size of [16, 32, 64, 128, 256, 512, 1024]) {
      mac[size] = tile(size);
    }
    write(
      'build/icon.icns',
      icns([
        ['icp4', mac[16]],
        ['icp5', mac[32]],
        ['icp6', mac[64]],
        ['ic07', mac[128]],
        ['ic08', mac[256]],
        ['ic09', mac[512]],
        ['ic10', mac[1024]],
        ['ic11', mac[32]],
        ['ic12', mac[64]],
        ['ic13', mac[256]],
        ['ic14', mac[512]]
      ])
    );

    const filled = await capture(full);
    const square = {};
    for (const size of [16, 24, 32, 48, 64, 96, 128, 256, 512]) {
      square[size] = filled(size);
    }
    write('build/icon.ico', ico([16, 24, 32, 48, 64, 128, 256].map((size) => [size, square[size]])));
    for (const size of [16, 32, 48, 64, 128, 256, 512]) {
      write(`build/icons/${size}x${size}.png`, square[size]);
    }
    write('app/static/icon.png', square[256]);
    write('app/static/icon96x96.png', square[96]);
    write('assets/logo.png', mac[512]);
    app.exit(0);
  } catch (err) {
    console.error(err);
    app.exit(1);
  }
});
