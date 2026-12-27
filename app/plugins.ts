/* eslint-disable eslint-comments/disable-enable-pair */
/* eslint-disable @typescript-eslint/no-unsafe-return */

import {exec, execFile} from 'child_process';
import {readFileSync, readdirSync, writeFileSync} from 'fs';
import {resolve, basename} from 'path';
import {promisify} from 'util';

import {app, dialog, ipcMain as _ipcMain} from 'electron';
import type {BrowserWindow, App, MenuItemConstructorOptions} from 'electron';
import React from 'react';

import Config from 'electron-store';
import ms from 'ms';
import ReactDom from 'react-dom';

import type {configOptions} from '../typings/config';

import * as config from './config';
import {plugs} from './config/paths';
import notify from './notify';
import {availableExtensions} from './plugins/extensions';
import {install} from './plugins/install';
import {preferInstalled, updateRange} from './utils/builtin-plugins';
import mapKeys from './utils/map-keys';

// local storage
const cache = new Config();

const path = plugs.base;
const localPath = plugs.local;
const builtinPath = plugs.builtin;

patchModuleLoad();

// caches
let plugins = config.getPlugins();
let paths = getPaths();
let id = getId(plugins);
let modules = requirePlugins();

// What decides whether an install is due: the user's plugins, and the
// built-in ones this Chatty carries (a new Chatty brings new versions).
function getId(plugins_: any) {
  return JSON.stringify({...plugins_, builtin: getBundledPlugins()});
}

const watchers: (() => unknown)[] = [];

// we listen on configuration updates to trigger
// plugin installation
config.subscribe(() => {
  const plugins_ = config.getPlugins();
  if (plugins !== plugins_) {
    const id_ = getId(plugins_);
    if (id !== id_) {
      id = id_;
      plugins = plugins_;
      updatePlugins();
    }
  }
});

// patching Module._load
// so plugins can `require` them without needing their own version
// https://github.com/vercel/hyper/issues/619
function patchModuleLoad() {
  const Module = require('module');
  const originalLoad = Module._load;
  Module._load = function _load(modulePath: string) {
    // PLEASE NOTE: Code changes here, also need to be changed in
    // lib/utils/plugins.js
    switch (modulePath) {
      case 'react':
        // DEPRECATED
        return React;
      case 'react-dom':
        // DEPRECATED
        return ReactDom;
      case 'hyper/component':
        // DEPRECATED
        return React.PureComponent;
      // These return Object, since they work differently on the backend, than on the frontend.
      // Still needs to be here, to prevent errors, while loading plugins.
      case 'hyper/Notification':
      case 'hyper/notify':
      case 'hyper/decorate':
        return Object;
      default:
        // eslint-disable-next-line prefer-rest-params
        return originalLoad.apply(this, arguments);
    }
  };
}

function checkDeprecatedExtendKeymaps() {
  modules.forEach((plugin) => {
    if (plugin.extendKeymaps) {
      notify('Plugin warning!', `"${plugin._name}" use deprecated "extendKeymaps" handler`);
      return;
    }
  });
}

let updating = false;

function updatePlugins({force = false, quiet = false} = {}) {
  if (updating) {
    return quiet ? undefined : notify('Plugin update in progress');
  }
  updating = true;
  syncPackageJSON();
  const id_ = id;
  install((err) => {
    updating = false;

    if (err) {
      if (quiet) {
        console.error('[plugins] update check failed:', err);
      } else {
        notify('Error updating plugins.', err, {error: err});
      }
    } else {
      // flag successful plugin update
      cache.set('hyper.plugins', id_);

      // cache paths
      paths = getPaths();

      // clear require cache
      clearCache();

      // cache modules
      modules = requirePlugins();

      const loaded = modules.length;
      const total = paths.plugins.length + paths.localPlugins.length;
      const pluginVersions = JSON.stringify(getPluginVersions());
      // A first run has nothing stored: with no plugins of the user's, that is no change.
      const changed = (cache.get('hyper.plugin-versions') ?? '[]') !== pluginVersions && loaded === total;
      cache.set('hyper.plugin-versions', pluginVersions);

      // notify watchers
      watchers.forEach((fn) => {
        fn();
      });

      if (force || changed) {
        if (changed) {
          notify('Plugins Updated', 'Restart the app or hot-reload with "View" > "Reload" to enjoy the updates!');
        } else {
          notify('Plugins Updated', 'No changes!');
        }
        checkDeprecatedExtendKeymaps();
      }
    }
  });
}

// The user's plugins: the built-in ones come and go with Chatty itself, and
// are not something to announce as "updated".
function getPluginVersions() {
  const paths_ = paths.plugins.concat(paths.localPlugins).filter((path_) => path_.indexOf(builtinPath) !== 0);
  return paths_.map((path_) => {
    let version: string | null = null;
    try {
      version = require(resolve(path_, 'package.json')).version;
      //eslint-disable-next-line no-empty
    } catch (_err) {}
    return [basename(path_), version];
  });
}

function clearCache() {
  // trigger unload hooks
  modules.forEach((mod) => {
    if (mod.onUnload) {
      mod.onUnload(app);
    }
  });

  // clear require cache
  for (const entry in require.cache) {
    if (entry.indexOf(path) === 0 || entry.indexOf(localPath) === 0 || entry.indexOf(builtinPath) === 0) {
      delete require.cache[entry];
    }
  }
}

export {updatePlugins};

export const getLoadedPluginVersions = () => {
  return modules.map((mod) => ({name: mod._name, version: mod._version}));
};

// we schedule the initial plugins update
// a bit after the user launches the terminal
// to prevent slowness
if (cache.get('hyper.plugins') !== id || process.env.HYPER_FORCE_UPDATE) {
  // install immediately if the user changed plugins
  console.log('plugins have changed / not init, scheduling plugins installation');
  setTimeout(() => {
    updatePlugins();
  }, 1000);
} else if (config.getConfig()?.autoUpdatePlugins) {
  // Every launch looks for newer versions, of the built-in plugins included.
  // Quietly: being offline is not something to report at each start.
  setTimeout(() => {
    updatePlugins({quiet: true});
  }, 5000);
}

(() => {
  const baseConfig = config.getConfig();
  if (baseConfig['autoUpdatePlugins']) {
    // otherwise update plugins every 5 hours
    // A string from the user's config ('5h'), which @types/ms 2 can't check.
    const interval =
      baseConfig['autoUpdatePlugins'] === true ? '5h' : (baseConfig['autoUpdatePlugins'] as ms.StringValue);
    setInterval(updatePlugins, ms(interval));
  }
})();

function syncPackageJSON() {
  const dependencies: Record<string, string> = {...builtinDependencies(), ...toDependencies(plugins)};
  const pkg = {
    name: 'chatty-plugins',
    description: 'Auto-generated from `chatty.json`!',
    private: true,
    version: '0.0.1',
    repository: 'diillson/chatty',
    license: 'MIT',
    homepage: 'https://github.com/diillson/chatty',
    dependencies
  };

  const file = resolve(path, 'package.json');
  try {
    writeFileSync(file, JSON.stringify(pkg, null, 2));
  } catch (_err) {
    alert(`An error occurred writing to ${file}`);
  }
}

function alert(message: string) {
  void dialog.showMessageBox({
    message,
    buttons: ['Ok']
  });
}

function toDependencies(plugins_: {plugins: string[]}) {
  const obj: Record<string, string> = {};
  plugins_.plugins.forEach((plugin) => {
    const regex = /.(@|#)/;
    const match = regex.exec(plugin);

    if (match) {
      const index = match.index + 1;
      const pieces: string[] = [];

      pieces[0] = plugin.substring(0, index);
      pieces[1] = plugin.substring(index + 1, plugin.length);
      obj[pieces[0]] = pieces[1];
    } else {
      obj[plugin] = 'latest';
    }
  });
  return obj;
}

export const subscribe = (fn: () => unknown) => {
  watchers.push(fn);
  return () => {
    watchers.splice(watchers.indexOf(fn), 1);
  };
};

// The plugins Chatty ships with, by name, with the version bundled in the app.
function getBundledPlugins(): Record<string, string> {
  const bundled: Record<string, string> = {};
  let names: string[] = [];
  try {
    names = readdirSync(builtinPath);
  } catch (_err) {
    // A checkout that never fetched them.
  }
  for (const name of names) {
    try {
      bundled[name] = require(resolve(builtinPath, name, 'package.json')).version;
    } catch (_err) {
      // Not a plugin.
    }
  }
  return bundled;
}

// The built-in plugins Chatty manages. One the user lists in `plugins` or
// `localPlugins` is theirs (another version, a checkout), and
// `disabledBuiltinPlugins` in the config turns one off.
function getManagedBuiltins(): Record<string, string> {
  const listed = new Set(
    [...Object.keys(toDependencies(plugins)), ...plugins.localPlugins].map((name) => basename(name))
  );
  const disabled = new Set(config.getConfig()?.disabledBuiltinPlugins ?? []);
  const managed: Record<string, string> = {};
  for (const [name, version] of Object.entries(getBundledPlugins())) {
    if (!listed.has(name) && !disabled.has(name)) {
      managed[name] = version;
    }
  }
  return managed;
}

// What npm is asked for, so that the built-in plugins update like any other.
function builtinDependencies(): Record<string, string> {
  const dependencies: Record<string, string> = {};
  for (const [name, version] of Object.entries(getManagedBuiltins())) {
    const range = updateRange(version);
    if (range) {
      dependencies[name] = range;
    }
  }
  return dependencies;
}

// Each built-in plugin from where its newest copy is: the one npm installed,
// when it is newer than the bundled one, or the bundled one.
function getBuiltinPaths() {
  return Object.entries(getManagedBuiltins()).map(([name, bundled]) => {
    const installedPath = resolve(path, 'node_modules', name);
    let installed: string | undefined;
    try {
      installed = JSON.parse(readFileSync(resolve(installedPath, 'package.json'), 'utf8')).version;
    } catch (_err) {
      // Not installed (yet).
    }
    return preferInstalled(bundled, installed) ? installedPath : resolve(builtinPath, name);
  });
}

function getPaths() {
  const result = {
    plugins: [
      ...getBuiltinPaths(),
      ...plugins.plugins.map((name) => {
        return resolve(path, 'node_modules', name.split('#')[0]);
      })
    ],
    localPlugins: plugins.localPlugins.map((name) => {
      return resolve(localPath, name);
    })
  };
  console.log('[plugins] paths:', JSON.stringify(result));
  return result;
}

// expose to renderer
export {getPaths};

// get paths from renderer
export const getBasePaths = () => {
  return {path, localPath, builtinPath};
};

function requirePlugins(): any[] {
  const {plugins: plugins_, localPlugins} = paths;
  console.log('[plugins] requirePlugins: plugins=', plugins_, 'localPlugins=', localPlugins);

  const load = (path_: string) => {
    let mod: Record<string, any>;
    console.log('[plugins] loading:', path_);
    try {
      mod = require(path_);
      const exposed = mod && Object.keys(mod).some((key) => availableExtensions.has(key));
      if (!exposed) {
        console.warn('[plugins] plugin exposes no extension API methods:', path_);
        notify('Plugin error!', `${`Plugin "${basename(path_)}" does not expose any `}extension API methods`);
        return;
      }

      // populate the name for internal errors here
      mod._name = basename(path_);
      try {
        mod._version = require(resolve(path_, 'package.json')).version;
      } catch (_err) {
        console.warn(`No package.json found in ${path_}`);
      }
      console.log(`[plugins] loaded: ${mod._name} (${mod._version})`);

      return mod;
    } catch (_err) {
      const err = _err as {code: string; message: string; stack?: string};
      console.error(`[plugins] failed to load "${basename(path_)}" (${path_}):`, err.message);
      console.error('[plugins] stack:', err.stack);
      if (err.code === 'MODULE_NOT_FOUND') {
        console.warn(`[plugins] MODULE_NOT_FOUND for "${basename(path_)}": ${err.message}`);
      } else {
        notify('Plugin error!', `Plugin "${basename(path_)}" failed to load (${err.message})`, {error: err});
      }
    }
  };

  return [
    ...localPlugins.filter((p) => basename(p) === 'migrated-hyper3-config'),
    ...plugins_,
    ...localPlugins.filter((p) => basename(p) !== 'migrated-hyper3-config')
  ]
    .map(load)
    .filter((v): v is Record<string, any> => Boolean(v));
}

export const onApp = (app_: App) => {
  modules.forEach((plugin) => {
    if (plugin.onApp) {
      try {
        plugin.onApp(app_);
      } catch (e) {
        notify('Plugin error!', `"${plugin._name}" has encountered an error. Check Developer Tools for details.`, {
          error: e
        });
      }
    }
  });
};

export const onWindowClass = (win: BrowserWindow) => {
  modules.forEach((plugin) => {
    if (plugin.onWindowClass) {
      try {
        plugin.onWindowClass(win);
      } catch (e) {
        notify('Plugin error!', `"${plugin._name}" has encountered an error. Check Developer Tools for details.`, {
          error: e
        });
      }
    }
  });
};

export const onWindow = (win: BrowserWindow) => {
  modules.forEach((plugin) => {
    if (plugin.onWindow) {
      try {
        plugin.onWindow(win);
      } catch (e) {
        notify('Plugin error!', `"${plugin._name}" has encountered an error. Check Developer Tools for details.`, {
          error: e
        });
      }
    }
  });
};

// decorates the base entity by calling plugin[key]
// for all the available plugins
function decorateEntity(base: any, key: string, type: 'object' | 'function') {
  let decorated = base;
  modules.forEach((plugin) => {
    if (plugin[key]) {
      let res;
      try {
        res = plugin[key](decorated);
      } catch (e) {
        notify('Plugin error!', `"${plugin._name}" when decorating ${key}`, {error: e});
        return;
      }
      if (res && (!type || typeof res === type)) {
        decorated = res;
      } else {
        notify('Plugin error!', `"${plugin._name}": invalid return type for \`${key}\``);
      }
    }
  });

  return decorated;
}

function decorateObject<T>(base: T, key: string): T {
  return decorateEntity(base, key, 'object');
}

function decorateClass(base: any, key: string) {
  return decorateEntity(base, key, 'function');
}

export const getDeprecatedConfig = () => {
  const deprecated: Record<string, {css: string[]}> = {};
  const baseConfig = config.getConfig();
  modules.forEach((plugin) => {
    if (!plugin.decorateConfig) {
      return;
    }
    // We need to clone config in case of plugin modifies config directly.
    let configTmp: configOptions;
    try {
      configTmp = plugin.decorateConfig(JSON.parse(JSON.stringify(baseConfig)));
    } catch (e) {
      notify('Plugin error!', `"${plugin._name}" has encountered an error. Check Developer Tools for details.`, {
        error: e
      });
      return;
    }
    const pluginCSSDeprecated = config.getDeprecatedCSS(configTmp);
    if (pluginCSSDeprecated.length === 0) {
      return;
    }
    deprecated[plugin._name] = {css: pluginCSSDeprecated};
  });
  return deprecated;
};

export const decorateMenu = (tpl: MenuItemConstructorOptions[]) => {
  return decorateObject(tpl, 'decorateMenu');
};

export const getDecoratedEnv = (baseEnv: Record<string, string>) => {
  return decorateObject(baseEnv, 'decorateEnv');
};

export const getDecoratedConfig = (profile: string) => {
  const baseConfig = config.getProfileConfig(profile);
  const decoratedConfig = decorateObject(baseConfig, 'decorateConfig');
  const fixedConfig = config.fixConfigDefaults(decoratedConfig);
  const translatedConfig = config.htermConfigTranslate(fixedConfig);
  return translatedConfig;
};

export const getDecoratedKeymaps = () => {
  const baseKeymaps = config.getKeymaps();
  // Ensure that all keys are in an array and don't use deprecated key combination`
  const decoratedKeymaps = mapKeys(decorateObject(baseKeymaps, 'decorateKeymaps'));
  return decoratedKeymaps;
};

export const getDecoratedBrowserOptions = <T>(defaults: T): T => {
  return decorateObject(defaults, 'decorateBrowserOptions');
};

export const decorateWindowClass = <T>(defaults: T): T => {
  return decorateObject(defaults, 'decorateWindowClass');
};

export const decorateSessionOptions = <T>(defaults: T): T => {
  return decorateObject(defaults, 'decorateSessionOptions');
};

export const decorateSessionClass = <T>(Session: T): T => {
  return decorateClass(Session, 'decorateSessionClass');
};

export {toDependencies as _toDependencies};

const ipcMain = _ipcMain;

ipcMain.handle('child_process.exec', (event, command, options) => {
  return promisify(exec)(command, options);
});

ipcMain.handle('child_process.execFile', (event, file, args, options) => {
  return promisify(execFile)(file, args, options);
});

ipcMain.handle('getLoadedPluginVersions', () => getLoadedPluginVersions());
ipcMain.handle('getPaths', () => getPaths());
ipcMain.handle('getBasePaths', () => getBasePaths());
ipcMain.handle('getDeprecatedConfig', () => getDeprecatedConfig());
ipcMain.handle('getDecoratedConfig', (e, profile) => getDecoratedConfig(profile));
ipcMain.handle('getDecoratedKeymaps', () => getDecoratedKeymaps());
