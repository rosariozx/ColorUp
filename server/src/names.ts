/** NFC, full-width spaces to spaces, collapse whitespace runs, trim. */
export function normName(s: string): string {
  return s.normalize("NFC").replace(/　/g, " ").replace(/\s+/g, " ").trim();
}

/** Player identity key (before alias resolution). */
export function playerKey(s: string): string {
  return normName(s).toLowerCase();
}
