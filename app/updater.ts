// Updates: Chatty looks at its own GitHub releases and tells the user when a
// newer one is out, with a link to it. It never downloads or replaces itself:
// the installers are not code-signed, and an app that swaps its own binary
// for an unsigned download is not something to do on anyone's behalf.
//
// `disableAutoUpdates` turns the background check off; `updateChannel:
// "canary"` (or running a pre-release build) includes pre-releases.

import {app, dialog, shell} from 'electron';
import type {BrowserWindow} from 'electron';

import fetch from 'electron-fetch';
import ms from 'ms';

import {getDefaultProfile} from './config';
import {version} from './package.json';
import {getDecoratedConfig} from './plugins';
import {followsCanary, newerRelease} from './utils/release-check';
import type {NewerRelease, PublishedRelease} from './utils/release-check';

const RELEASES_API = 'https://api.github.com/repos/diillson/chatty/releases?per_page=30';
const RELEASES_PAGE = 'https://github.com/diillson/chatty/releases';

const windows = new Set<BrowserWindow>();
let started = false;
let announced: string | undefined;

const settings = () => {
  const config = getDecoratedConfig(getDefaultProfile());
  return {
    enabled: !config?.disableAutoUpdates,
    canary: followsCanary(config?.updateChannel, version)
  };
};

const fetchNewer = async (canary: boolean): Promise<NewerRelease | null> => {
  const res = await fetch(RELEASES_API, {
    headers: {Accept: 'application/vnd.github+json', 'User-Agent': `Chatty/${version}`}
  });
  if (!res.ok) {
    throw new Error(`GitHub answered ${res.status}`);
  }
  return newerRelease(version, await res.json<PublishedRelease[]>(), canary);
};

const announce = (release: NewerRelease, win: BrowserWindow) => {
  if (win.isDestroyed()) {
    return;
  }
  win.rpc.emit('update available', {
    releaseNotes: release.notes,
    releaseName: release.name,
    releaseUrl: release.url,
    canInstall: false
  });
};

const check = async () => {
  const {enabled, canary} = settings();
  if (!enabled) {
    return;
  }
  try {
    const release = await fetchNewer(canary);
    // Once per release and window: the notice stays up until dismissed.
    if (release && release.name !== announced) {
      announced = release.name;
      windows.forEach((win) => announce(release, win));
    }
  } catch (err) {
    console.error('Error checking for updates', err);
  }
};

// Chatty › Check for Updates… (macOS) and Help › Check for Updates… elsewhere:
// asked for by the user, so it answers either way and ignores disableAutoUpdates.
export const checkForUpdatesNow = async () => {
  try {
    const release = await fetchNewer(settings().canary);
    if (!release) {
      void dialog.showMessageBox({type: 'info', message: 'Chatty is up to date', detail: `Version ${version}`});
      return;
    }
    const {response} = await dialog.showMessageBox({
      type: 'info',
      message: `Chatty ${release.name} is available`,
      detail: `You have version ${version}.`,
      buttons: ['Open the download page', 'Later'],
      defaultId: 0,
      cancelId: 1
    });
    if (response === 0) {
      void shell.openExternal(release.url || RELEASES_PAGE);
    }
  } catch (err) {
    void dialog.showMessageBox({
      type: 'warning',
      message: 'Could not check for updates',
      detail: err instanceof Error ? err.message : String(err)
    });
  }
};

const updater = (win: BrowserWindow) => {
  windows.add(win);
  win.on('closed', () => windows.delete(win));

  if (!started) {
    started = true;
    void check();
    setInterval(() => void check(), ms('6h'));
    app.config.subscribe(() => {
      // A channel change can make a release count that did not before.
      void check();
    });
    return;
  }
  // A later window learns of a release the first one was already told about.
  if (announced) {
    void fetchNewer(settings().canary)
      .then((release) => release && announce(release, win))
      .catch((err) => console.error('Error checking for updates', err));
  }
};

export default updater;
