import test from 'ava';

import {posixCandidates, resolveLang} from '../../app/utils/system-locale';

const all = () => true;
const only =
  (...names: string[]) =>
  (name: string) =>
    names.includes(name);

test('resolveLang() keeps the LANG the app was started with', (t) => {
  t.is(resolveLang({LANG: 'fr_FR.ISO8859-1'}, ['pt-BR'], all), 'fr_FR.ISO8859-1');
});

test('resolveLang() uses the system language when there is no LANG', (t) => {
  t.is(resolveLang({}, ['pt-BR', 'en-US'], all), 'pt_BR.UTF-8');
});

test('resolveLang() does not take an empty, C or POSIX LANG as a choice', (t) => {
  t.is(resolveLang({LANG: ''}, ['pt-BR'], all), 'pt_BR.UTF-8');
  t.is(resolveLang({LANG: 'C'}, ['pt-BR'], all), 'pt_BR.UTF-8');
  t.is(resolveLang({LANG: 'C.UTF-8'}, ['pt-BR'], all), 'pt_BR.UTF-8');
  t.is(resolveLang({LANG: 'POSIX'}, ['pt-BR'], all), 'pt_BR.UTF-8');
});

test('resolveLang() falls back to the usual region of the language', (t) => {
  t.is(resolveLang({}, ['en-BR'], only('en_US', 'pt_BR')), 'en_US.UTF-8');
  t.is(resolveLang({}, ['de'], all), 'de_DE.UTF-8');
  t.is(resolveLang({}, ['es-419'], all), 'es_ES.UTF-8');
});

test('resolveLang() moves on to the next language the machine can serve', (t) => {
  t.is(resolveLang({}, ['xx-YY', 'pt-BR'], only('pt_BR')), 'pt_BR.UTF-8');
});

test('resolveLang() ends in en_US when nothing fits', (t) => {
  t.is(resolveLang({}, [], all), 'en_US.UTF-8');
  t.is(
    resolveLang({}, ['pt-BR'], () => false),
    'en_US.UTF-8'
  );
  t.is(resolveLang({}, ['', '???'], all), 'en_US.UTF-8');
});

test('posixCandidates() drops the script and anything after "@"', (t) => {
  t.deepEqual(posixCandidates('zh-Hans-CN'), ['zh_CN']);
  t.deepEqual(posixCandidates('pt_BR@rg=ptzzzz'), ['pt_BR']);
  t.deepEqual(posixCandidates('pt-PT'), ['pt_PT', 'pt_BR']);
});
