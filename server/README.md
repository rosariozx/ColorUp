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

   It prints the Worker's address, e.g. `https://colorup-records.<you>.workers.dev`.
   That is `<worker>` below.

   In the commands below, replace `<worker>` and `<ADMIN_TOKEN>` with your values,
   **including the angle brackets** (e.g. `https://colorup-records.you.workers.dev`,
   not `https://<colorup-records.you.workers.dev>`). The `curl` quoting is for
   macOS/Linux shells (Terminal, bash, zsh); on Windows use WSL or Git Bash.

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

Uploaded games are kept until the owner removes them or the group is deleted. To
delete a group and everything in it (cannot be undone), run these in order,
children before the group itself:

```bash
npx wrangler d1 execute colorup --remote --command "DELETE FROM games WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz')"
npx wrangler d1 execute colorup --remote --command "DELETE FROM seasons WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz')"
npx wrangler d1 execute colorup --remote --command "DELETE FROM aliases WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz')"
npx wrangler d1 execute colorup --remote --command "DELETE FROM hidden_players WHERE group_id = (SELECT id FROM groups WHERE slug = 'arrowfest-sbsz')"
npx wrangler d1 execute colorup --remote --command "DELETE FROM groups WHERE slug = 'arrowfest-sbsz'"
```

Replace `arrowfest-sbsz` with the group's slug.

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
with the `curl` in step 7 against `http://localhost:8787` and the `ADMIN_TOKEN`
from `.dev.vars`. `.dev.vars` is gitignored; never commit it.
