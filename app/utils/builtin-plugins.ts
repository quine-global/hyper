// The plugins Chatty ships with (builtin-plugins.json) keep themselves up to
// date: the copy inside the app is the floor, which works offline and on the
// first launch, and a newer release from npm, installed beside the user's own
// plugins, takes its place.
import semver from 'semver';

/**
 * The npm range a built-in plugin may update within: from the bundled version
 * up to, and not including, the next major one. A new major version comes
 * with a new Chatty, which bundles it.
 */
export const updateRange = (bundled: string): string | null => {
  const version = semver.valid(bundled);
  return version ? `>=${version} <${semver.major(version) + 1}.0.0` : null;
};

/** Whether the copy npm installed should be loaded instead of the bundled one. */
export const preferInstalled = (bundled: string | undefined, installed: string | undefined): boolean => {
  if (!bundled || !installed || !semver.valid(bundled) || !semver.valid(installed)) {
    return false;
  }
  const range = updateRange(bundled);
  return semver.gt(installed, bundled) && range !== null && semver.satisfies(installed, range);
};
