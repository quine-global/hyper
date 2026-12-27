import test from 'ava';

import {quotePath} from '../../lib/utils/shell-path';

test('quotePath() keeps a plain path as one quoted word', (t) => {
  t.is(quotePath('/tmp/demo', 'linux'), "'/tmp/demo'");
});

test('quotePath() neutralises spaces and shell characters', (t) => {
  t.is(quotePath('/tmp/my dir/$(id);`x`\\n', 'darwin'), "'/tmp/my dir/$(id);`x`\\n'");
});

test('quotePath() escapes a single quote inside the path', (t) => {
  t.is(quotePath("/tmp/it's", 'linux'), "'/tmp/it'\\''s'");
});

test('quotePath() wraps a Windows path in double quotes', (t) => {
  t.is(quotePath('C:\\Users\\demo\\my dir', 'win32'), '"C:\\Users\\demo\\my dir"');
  t.is(quotePath('C:\\a"b', 'win32'), '"C:\\ab"');
});
