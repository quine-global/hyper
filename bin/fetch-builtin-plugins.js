// Puts the plugins Chatty ships with (builtin-plugins.json) into
// build/builtin-plugins/<name>, from where electron-builder copies them into
// the app's resources and `pnpm run app` loads them.
//
// Each one is a pinned npm version whose tarball must match the recorded
// integrity hash; a version already in place is left alone.
const crypto = require('crypto');
const fs = require('fs');
const https = require('https');
const os = require('os');
const path = require('path');

const tar = require('tar');

const root = path.resolve(__dirname, '..');
const target = path.join(root, 'build', 'builtin-plugins');
const REGISTRY = 'https://registry.npmjs.org';

const download = (url, redirects = 5) =>
  new Promise((resolve, reject) => {
    https
      .get(url, (res) => {
        if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location && redirects > 0) {
          res.resume();
          resolve(download(new URL(res.headers.location, url).toString(), redirects - 1));
          return;
        }
        if (res.statusCode !== 200) {
          res.resume();
          reject(new Error(`${url}: HTTP ${res.statusCode}`));
          return;
        }
        const chunks = [];
        res.on('data', (chunk) => chunks.push(chunk));
        res.on('end', () => resolve(Buffer.concat(chunks)));
        res.on('error', reject);
      })
      .on('error', reject);
  });

const installed = (dir) => {
  try {
    return JSON.parse(fs.readFileSync(path.join(dir, 'package.json'), 'utf8')).version;
  } catch (_err) {
    return undefined;
  }
};

const main = async () => {
  const plugins = JSON.parse(fs.readFileSync(path.join(root, 'builtin-plugins.json'), 'utf8'));
  fs.mkdirSync(target, {recursive: true});

  for (const {name, version, integrity} of plugins) {
    const dir = path.join(target, name);
    if (installed(dir) === version) {
      console.log(`builtin plugin ${name}@${version}: already in place`);
      continue;
    }
    const [algorithm, expected] = integrity.split(/-(.*)/s);
    if (algorithm !== 'sha512' || !expected) {
      throw new Error(`${name}: integrity must be a sha512 hash`);
    }
    const tarball = await download(`${REGISTRY}/${name}/-/${name}-${version}.tgz`);
    const actual = crypto.createHash('sha512').update(tarball).digest('base64');
    if (actual !== expected) {
      throw new Error(`${name}@${version}: integrity mismatch (got sha512-${actual})`);
    }
    const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'chatty-plugin-')), 'plugin.tgz');
    fs.writeFileSync(file, tarball);
    fs.rmSync(dir, {recursive: true, force: true});
    fs.mkdirSync(dir, {recursive: true});
    // npm tarballs hold everything under package/.
    await tar.x({file, cwd: dir, strip: 1});
    fs.rmSync(path.dirname(file), {recursive: true, force: true});
    console.log(`builtin plugin ${name}@${version}: fetched`);
  }

  // Whatever is no longer listed goes away.
  const wanted = new Set(plugins.map((p) => p.name));
  for (const entry of fs.readdirSync(target)) {
    if (!wanted.has(entry)) {
      fs.rmSync(path.join(target, entry), {recursive: true, force: true});
    }
  }
};

main().catch((err) => {
  console.error(err.message);
  process.exit(1);
});
