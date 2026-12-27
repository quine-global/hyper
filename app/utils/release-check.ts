// Which published release, if any, is newer than the running version.
// The list is GitHub's (GET /repos/<owner>/<repo>/releases), newest first.
import semver from 'semver';

export interface PublishedRelease {
  tag_name: string;
  html_url: string;
  body?: string | null;
  published_at?: string | null;
  draft?: boolean;
  prerelease?: boolean;
}

export interface NewerRelease {
  name: string;
  notes: string;
  url: string;
  date: Date;
}

/**
 * The newest release above `current`. Drafts never count; pre-releases only
 * when `canary` is on (the "canary" update channel, or a pre-release build).
 */
export const newerRelease = (current: string, releases: PublishedRelease[], canary: boolean): NewerRelease | null => {
  let best: {version: string; release: PublishedRelease} | null = null;
  for (const release of releases) {
    const version = semver.valid(semver.clean(release.tag_name ?? '', {loose: true}));
    if (!version || release.draft) {
      continue;
    }
    if ((release.prerelease || semver.prerelease(version)) && !canary) {
      continue;
    }
    if (semver.gt(version, current) && (!best || semver.gt(version, best.version))) {
      best = {version, release};
    }
  }
  if (!best) {
    return null;
  }
  const {release} = best;
  return {
    name: release.tag_name,
    notes: release.body ?? '',
    url: release.html_url,
    date: release.published_at ? new Date(release.published_at) : new Date()
  };
};

/** A pre-release build follows pre-releases, whatever `updateChannel` says. */
export const followsCanary = (updateChannel: string | undefined, version: string) =>
  updateChannel === 'canary' || semver.prerelease(version) !== null;
