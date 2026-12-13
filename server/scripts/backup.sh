#!/bin/bash
# Saves a full copy of the live group-records database (every group, game,
# season, alias and hidden player) to a dated .sql file on this Mac.
#
#   cd ~/Documents/GitHub/ColorUp/server && scripts/backup.sh
#
# Files go to ~/Documents/ColorUp backups/ (override with BACKUP_DIR), readable
# only by you. They hold player names and results plus hashed keys; no plain
# keys or tokens. Set LOCAL=1 to export the `wrangler dev` database instead.
set -euo pipefail
cd "$(dirname "$0")/.."

DIR="${BACKUP_DIR:-$HOME/Documents/ColorUp backups}"
mkdir -p "$DIR"
chmod 700 "$DIR"
WHERE=--remote
[ "${LOCAL:-}" = 1 ] && WHERE=--local
OUT="$DIR/colorup-$(date +%Y-%m-%d-%H%M)${LOCAL:+-local}.sql"

umask 077
npx wrangler d1 export colorup "$WHERE" --output "$OUT"

if ! grep -q 'CREATE TABLE.*games' "$OUT"; then
  echo "Backup looks wrong (no games table): $OUT" >&2
  exit 1
fi
games=$(grep -c 'INSERT INTO "\{0,1\}games"\{0,1\} ' "$OUT" || true)
groups=$(grep -c 'INSERT INTO "\{0,1\}groups"\{0,1\} ' "$OUT" || true)
echo
echo "Saved $OUT"
echo "  $groups group(s), $games game(s), $(du -h "$OUT" | cut -f1)"
echo "Older backups: $(ls "$DIR"/colorup-*.sql 2>/dev/null | wc -l | tr -d ' ') file(s) in $DIR"
