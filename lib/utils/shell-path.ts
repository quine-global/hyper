/**
 * Quotes a path so the shell reads it as a single word, whatever characters
 * it holds: the path is typed into the user's shell, not run by Chatty.
 */
export function quotePath(path: string, platform: NodeJS.Platform = process.platform): string {
  if (platform === 'win32') {
    // A Windows path cannot hold a double quote, so wrapping it is enough.
    return `"${path.replace(/"/g, '')}"`;
  }
  // Inside single quotes nothing is special; a quote itself closes them,
  // is written escaped, and opens them again.
  return `'${path.replace(/'/g, "'\\''")}'`;
}
