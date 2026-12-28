const FALLBACK_LOCALE = 'en_US';

const hasUsableLang = (lang: string | undefined): lang is string => {
  if (!lang) {
    return false;
  }
  const name = lang.split('.')[0];
  return name !== '' && name !== 'C' && name !== 'POSIX';
};

const defaultRegion = (language: string): string | undefined => {
  try {
    return new Intl.Locale(language).maximize().region;
  } catch (_err) {
    return undefined;
  }
};

// Turns a BCP 47 tag ("pt-BR", "zh-Hans-CN", "de") into the POSIX names worth
// trying, most specific first. A tag whose own region gives no POSIX locale
// ("en-BR", "es-419") falls back to the usual region of its language.
export const posixCandidates = (tag: string): string[] => {
  const parts = tag
    .split('@')[0]
    .split(/[-_]/)
    .filter((part) => part !== '');
  const language = parts[0]?.toLowerCase();
  if (!language || !/^[a-z]{2,3}$/.test(language)) {
    return [];
  }
  const candidates: string[] = [];
  const region = parts.slice(1).find((part) => /^[a-zA-Z]{2}$/.test(part));
  if (region) {
    candidates.push(`${language}_${region.toUpperCase()}`);
  }
  const usual = defaultRegion(language);
  if (usual && /^[A-Z]{2}$/.test(usual)) {
    const name = `${language}_${usual}`;
    if (!candidates.includes(name)) {
      candidates.push(name);
    }
  }
  return candidates;
};

// Value of LANG for a new shell. A LANG the app was started with is kept, as a
// terminal should pass on what it was given. An app opened from the desktop
// has none, so the language set in the system is used. `systemLocales` holds
// the system's BCP 47 tags by preference; `isAvailable` tells whether the
// machine has a given POSIX locale.
export const resolveLang = (
  env: Record<string, string | undefined>,
  systemLocales: string[],
  isAvailable: (name: string) => boolean
): string => {
  if (hasUsableLang(env.LANG)) {
    return env.LANG;
  }
  for (const tag of systemLocales) {
    const name = posixCandidates(tag).find(isAvailable);
    if (name) {
      return `${name}.UTF-8`;
    }
  }
  return `${FALLBACK_LOCALE}.UTF-8`;
};
