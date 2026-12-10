import cp from 'child_process';

import ms from 'ms';
import Queue from 'queue';

import {yarn, plugs} from '../config/paths';

export const install = (fn: (err: string | null) => void) => {
  // autostart: queue 7's start() throws while the queue is running.
  const spawnQueue = new Queue({concurrency: 1, autostart: true});
  function yarnFn(args: string[], cb: (err: string | null) => void) {
    const env = {
      NODE_ENV: 'production',
      ELECTRON_RUN_AS_NODE: 'true'
    };
    spawnQueue.push((end) => {
      const cmd = [process.execPath, yarn].concat(args).join(' ');
      console.log('Launching yarn:', cmd);

      cp.execFile(
        process.execPath,
        [yarn].concat(args),
        {
          cwd: plugs.base,
          env,
          timeout: ms('5m'),
          maxBuffer: 1024 * 1024
        },
        (err, stdout, stderr) => {
          if (err) {
            cb(stderr);
          } else {
            cb(null);
          }
          end?.();
        }
      );
    });
  }

  yarnFn(['install', '--no-emoji', '--no-lockfile', '--cache-folder', plugs.cache], (err) => {
    if (err) {
      return fn(err);
    }
    fn(null);
  });
};
