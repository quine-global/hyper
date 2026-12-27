import test from 'ava';

import {followsCanary, newerRelease} from '../../app/utils/release-check';
import type {PublishedRelease} from '../../app/utils/release-check';

const release = (tag: string, extra: Partial<PublishedRelease> = {}): PublishedRelease => ({
  tag_name: tag,
  html_url: `https://example.com/releases/${tag}`,
  body: `notes of ${tag}`,
  published_at: '2026-12-01T00:00:00Z',
  ...extra
});

test('newerRelease() finds nothing when the running version is the newest', (t) => {
  t.is(newerRelease('0.2.0', [release('v0.2.0'), release('v0.1.0')], false), null);
});

test('newerRelease() picks the highest version, whatever the order of the list', (t) => {
  const found = newerRelease('0.1.0', [release('v0.2.0'), release('v0.10.0'), release('v0.3.0')], false);
  t.is(found?.name, 'v0.10.0');
  t.is(found?.url, 'https://example.com/releases/v0.10.0');
  t.is(found?.notes, 'notes of v0.10.0');
});

test('newerRelease() leaves drafts out', (t) => {
  t.is(newerRelease('0.1.0', [release('v0.2.0', {draft: true})], true), null);
});

test('newerRelease() leaves pre-releases out of the stable channel', (t) => {
  const releases = [release('v0.3.0-beta.1', {prerelease: true}), release('v0.2.0')];
  t.is(newerRelease('0.1.0', releases, false)?.name, 'v0.2.0');
  t.is(newerRelease('0.1.0', releases, true)?.name, 'v0.3.0-beta.1');
});

test('newerRelease() treats a pre-release version as one even when GitHub does not flag it', (t) => {
  t.is(newerRelease('0.1.0', [release('v0.2.0-rc.1')], false), null);
});

test('newerRelease() skips tags that are not versions', (t) => {
  t.is(newerRelease('0.1.0', [release('nightly'), release('v0.1.1')], false)?.name, 'v0.1.1');
});

test('followsCanary() follows the config, and a pre-release build always does', (t) => {
  t.false(followsCanary('stable', '0.1.0'));
  t.false(followsCanary(undefined, '0.1.0'));
  t.true(followsCanary('canary', '0.1.0'));
  t.true(followsCanary('stable', '0.2.0-beta.1'));
});
