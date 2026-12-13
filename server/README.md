# ColorUp group records server

A Cloudflare Worker with a D1 database. It stores the games hosts add to a group
and serves the group's scoreboard at `/s/<slug>`. Optional: the app works fully
without it.

- Worker name: `colorup-records` (`wrangler.jsonc`)
- D1 binding `DB`, database name `colorup`, migrations in `migrations/`
- Secrets: `ADMIN_TOKEN` (creates groups and resets owner keys) and
  `OWNER_VIEW_SECRET` (signs the owner's short-lived all-time links)

## Deploy

You need a Cloudflare account (the free plan is enough) and Node.js.

1. Install dependencies:

   ```bash
   cd server
   npm install
   ```

2. Sign in to Cloudflare. This opens a browser window to approve access:

   ```bash
   npx wrangler login
   ```

3. Create the database:

   ```bash
   npx wrangler d1 create colorup
   ```

   Copy the printed `database_id` into `wrangler.jsonc`, replacing
   `00000000-0000-0000-0000-000000000000`. If wrangler offers to add the binding
   to your config for you, decline: `wrangler.jsonc` already has the `DB` binding,
   so just paste the id.

4. Create the tables:

   ```bash
   npx wrangler d1 migrations apply colorup --remote
   ```

5. Set the two secrets. Each command prompts for a value; paste a long random
   string (for example the output of `openssl rand -hex 32`), a different one for
   each. Keep `ADMIN_TOKEN` somewhere safe: you need it for the steps below.

   ```bash
   npx wrangler secret put ADMIN_TOKEN
   npx wrangler secret put OWNER_VIEW_SECRET
   ```

6. Deploy:

   ```bash
   npx wrangler deploy
   ```

   It prints the Worker's address, e.g. `https://colorup-records.you.workers.dev`.
   Its host name, the part after `https://` (here
   `colorup-records.you.workers.dev`), is `<worker>` below, so
   `https://<worker>/api/admin/groups` becomes
   `https://colorup-records.you.workers.dev/api/admin/groups`.

   In the commands below, replace each whole `<…>` placeholder, **angle brackets
   included**, with your value: `<worker>` with that host name and
   `<ADMIN_TOKEN>` with your admin token (e.g. `Bearer abc123`, not
   `Bearer <abc123>`). The `curl` quoting is for macOS/Linux shells (Terminal,
   bash, zsh); on Windows use WSL or Git Bash.

7. Create the group:

   ```bash
   curl -X POST https://<worker>/api/admin/groups \
     -H "Authorization: Bearer <ADMIN_TOKEN>" \
     -H "content-type: application/json" \
     -d '{"slug":"arrowfest-sbsz","name":"Arrowfest","currency":"dollar","tz":"Asia/Taipei"}'
   ```

   The reply contains three links:

   - `links.join` (`https://<worker>/j/arrowfest-sbsz#…`): the **group key link**.
     This is what members paste into the app (home screen → Group → Join a group)
     so their settled games can be added to the scoreboard. Share it with hosts.
   - `links.owner` (`https://<worker>/o/arrowfest-sbsz#…`): the **owner link**.
     Paste it into the app on the owner's phone to get owner tools and the
     all-time view. **Keep it private**: anyone with it can remove games, merge or
     remove players, switch the public page off and reset the group key.
   - `links.public` (`https://<worker>/s/arrowfest-sbsz`): the scoreboard page.
     Anyone with this address can view it (it is not indexed by search engines).

   The keys are shown only once; the server stores only their hashes. Save the
   reply somewhere private.

## Back up

Run this every month or so, and before anything risky (a migration, deleting a
group):

```bash
cd ~/Documents/GitHub/ColorUp/server && scripts/backup.sh
```

It saves the whole live database to `~/Documents/ColorUp backups/colorup-<date>.sql`
(readable only by you) and prints how many groups and games it holds. The file
has player names and results and hashed keys, but no plain keys or the admin
token. Keep a copy somewhere other than this Mac (an external drive or iCloud
Drive). Cloudflare's own undo window (D1 Time Travel) is only a few weeks.

### Restore

Restore into a **new, empty** database, never on top of the live one:

1. `npx wrangler d1 create colorup-restored`
2. `npx wrangler d1 execute colorup-restored --remote --file "<backup file>"`
3. Check it: `npx wrangler d1 execute colorup-restored --remote --command "SELECT COUNT(*) FROM games"`
4. In `wrangler.jsonc`, change `database_name` to `colorup-restored` and
   `database_id` to the id from step 1, then `npx wrangler deploy`.

Groups, keys and links keep working, because they are stored in the database.

## Lost owner key

Make a new owner key (the old owner link stops working):

```bash
curl -X POST https://<worker>/api/admin/groups/arrowfest-sbsz/owner-key \
  -H "Authorization: Bearer <ADMIN_TOKEN>"
```

The reply is `{"ownerKey":"…"}`. The new owner link is
`https://<worker>/o/arrowfest-sbsz#<ownerKey>`. Keep it private.

A lost **group key** does not need the admin token: the owner can reset it from
the app's owner tools, then shares the new join link.

## Delete a group

Uploaded games are kept until the group is deleted, or a game or name is
permanently deleted as below. Removing a game or a player in the app's owner
tools only hides it: the record stays on the server, visible only to the owner
(who can restore it). To delete a group and everything in it (cannot be undone),
run these in order, children before the group itself:

```bash
npx wrangler d1 execute colorup --remote --command "DELETE FROM games WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz')"
npx wrangler d1 execute colorup --remote --command "DELETE FROM seasons WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz')"
npx wrangler d1 execute colorup --remote --command "DELETE FROM aliases WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz')"
npx wrangler d1 execute colorup --remote --command "DELETE FROM hidden_players WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz')"
npx wrangler d1 execute colorup --remote --command "DELETE FROM groups WHERE slug = 'arrowfest-sbsz'"
```

Replace `arrowfest-sbsz` with the group's slug.

## Permanently delete one game

Use this for a deletion request about a single game. It cannot be undone.

1. Ask the game's host to switch off **Add to group** for that game in the app
   (History → the game). Otherwise a later edit on their phone uploads it again.
2. Find the game's id (dates are UTC):

   ```bash
   npx wrangler d1 execute colorup --remote --command "SELECT id, date(created_at / 1000, 'unixepoch') AS day, deleted_at IS NOT NULL AS removed, (SELECT group_concat(json_extract(p.value, '$.name'), ', ') FROM json_each(games.payload, '$.players') p) AS players FROM games WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz') ORDER BY created_at"
   ```

3. Delete it, then bump the group's version so cached scoreboards refresh:

   ```bash
   npx wrangler d1 execute colorup --remote --command "DELETE FROM games WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz') AND id = '<game-id>'"
   npx wrangler d1 execute colorup --remote --command "UPDATE groups SET version = version + 1 WHERE slug = 'arrowfest-sbsz'"
   ```

## Permanently remove one person's name

Use this when someone asks for their name to be deleted. It rewrites that
person's name to `Removed player` in every game of the group (removed ones
included) and hides `Removed player` from the scoreboard. Everyone else's
results stay as they were. It cannot be undone.

1. Ask the hosts of games they played to switch off **Add to group** for those
   games; otherwise a later edit on a host's phone uploads the game again with
   the original name.
2. List every spelling of their name in the group, and the merges:

   ```bash
   npx wrangler d1 execute colorup --remote --command "SELECT DISTINCT json_extract(p.value, '$.name') AS name FROM games g, json_each(g.payload, '$.players') p WHERE g.group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz') AND json_extract(p.value, '$.name') LIKE '%leo%'"
   npx wrangler d1 execute colorup --remote --command "SELECT from_key, to_key FROM aliases WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz')"
   ```

   Include every spelling that is this person, including names merged into
   theirs. Below, `('Leo', 'leo z')` is the exact spellings as listed (case
   matters) and `('leo', 'leo z')` the same spellings in lower case. Write a
   `'` inside a name as `''`.

3. Rewrite the names, drop their merges and hidden-player rows, hide the
   placeholder and refresh cached scoreboards:

   ```bash
   npx wrangler d1 execute colorup --remote --command "UPDATE games SET payload = json_set(payload, '$.players', (SELECT json_group_array(CASE WHEN json_extract(p.value, '$.name') IN ('Leo', 'leo z') THEN json_set(p.value, '$.name', 'Removed player') ELSE json(p.value) END) FROM json_each(games.payload, '$.players') p)) WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz') AND EXISTS (SELECT 1 FROM json_each(games.payload, '$.players') p WHERE json_extract(p.value, '$.name') IN ('Leo', 'leo z'))"
   npx wrangler d1 execute colorup --remote --command "DELETE FROM aliases WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz') AND (from_key IN ('leo', 'leo z') OR to_key IN ('leo', 'leo z'))"
   npx wrangler d1 execute colorup --remote --command "DELETE FROM hidden_players WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz') AND key IN ('leo', 'leo z')"
   npx wrangler d1 execute colorup --remote --command "INSERT OR REPLACE INTO hidden_players (group_id, key, mode) VALUES ((SELECT id FROM groups WHERE slug = 'arrowfest-sbsz'), 'removed player', 'remove')"
   npx wrangler d1 execute colorup --remote --command "UPDATE groups SET version = version + 1 WHERE slug = 'arrowfest-sbsz'"
   ```

4. Check: the first query in step 2 should now return no rows.

## Local testing

No Cloudflare account needed.

```bash
cd server
npm install
npm test               # Vitest in the Workers runtime, with a fresh local D1
npx tsc --noEmit       # type check
```

To run the Worker locally with sample data (the Arrowfest fixture):

```bash
cp .dev.vars.example .dev.vars        # then edit the two values
npx wrangler d1 migrations apply colorup --local
npx wrangler d1 execute colorup --local --file=scripts/seed-local.sql
npm run dev                            # wrangler dev, http://localhost:8787
```

Open `http://localhost:8787/s/arrowfest-sbsz`. The seeded group's keys are dummy
values, so it cannot accept uploads or owner actions; create your own local group
with the `curl` in step 7, replacing `https://<worker>` with
`http://localhost:8787` and using the `ADMIN_TOKEN` from `.dev.vars`. The app
joins `https` links only, so test app uploads against a deployed Worker. `.dev.vars` is gitignored; never commit it.
