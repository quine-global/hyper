import test from 'ava';

import {preferInstalled, updateRange} from '../../app/utils/builtin-plugins';

test('updateRange() goes from the bundled version to the next major one', (t) => {
  t.is(updateRange('0.2.0'), '>=0.2.0 <1.0.0');
  t.is(updateRange('1.4.2'), '>=1.4.2 <2.0.0');
});

test('updateRange() has no range for something that is not a version', (t) => {
  t.is(updateRange('latest'), null);
});

test('preferInstalled() takes a newer version of the same major', (t) => {
  t.true(preferInstalled('0.2.0', '0.3.1'));
  t.true(preferInstalled('1.0.0', '1.0.1'));
});

test('preferInstalled() keeps the bundled copy when it is the same or newer', (t) => {
  t.false(preferInstalled('0.2.0', '0.2.0'));
  t.false(preferInstalled('0.3.0', '0.2.9'));
});

test('preferInstalled() never crosses a major version', (t) => {
  t.false(preferInstalled('0.9.0', '1.0.0'));
});

test('preferInstalled() keeps the bundled copy when a version is missing or malformed', (t) => {
  t.false(preferInstalled('0.2.0', undefined));
  t.false(preferInstalled(undefined, '0.3.0'));
  t.false(preferInstalled('0.2.0', 'next'));
});
