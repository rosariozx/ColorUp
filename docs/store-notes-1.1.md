# ColorUp 1.1 — store submission notes

Version `1.1.0` (build `7`); update `1.1.1` (build `8`). Nothing in this file is secret.

## Apple — App Review notes

Paste into App Store Connect → App Review Information → Notes:

> ColorUp 1.1 adds optional **group records**. A host can join a group with a link
> from the group's owner; after that, each settled game shows an "Add to <group>"
> switch, and games left switched on are uploaded so the group gets a shared
> scoreboard of player names and results. Nothing is uploaded unless a group has
> been joined and the switch is on for that game.
>
> The feature is entirely optional. The app works fully without joining a group:
> create a room, add players, enter buy-ins and chips, and tap Settle.
>
> To test group records: on the home screen tap "Group", paste this demo join
> link into "Join a group" and tap Join: `<DEMO JOIN LINK>`. Settle a game with
> "Add to <group>" on, then tap "View scoreboard" on the Group screen.
>
> ColorUp is not a gambling app. It does not take bets, hold money, or move funds;
> it is a calculator that tallies chips after a real-world card game.

Replace `<DEMO JOIN LINK>` with a join link for a throwaway demo group (create one
with the admin endpoint in `server/README.md`; never give reviewers the owner link).

## Apple — App Privacy label

Data types collected (only when a group is joined and a game is added):

| Data type | Linked to you | Used for tracking | Purpose |
|---|---|---|---|
| Contact Info → **Name** | No (Data Not Linked to You) | No | App Functionality |
| User Content → **Other User Content** (buy-ins, chips, game results) | No (Data Not Linked to You) | No | App Functionality |
| Identifiers → **Device ID** (random per-install id, used to stop other phones overwriting a host's games) | No (Data Not Linked to You) | No | App Functionality |

- Tracking: **No**, the app does not track users.
- No other data types are collected (no usage data, diagnostics, location or
  contacts).
- Privacy policy URL: https://rosariozx.github.io/ColorUp/privacy.html

## Google Play — Data safety

- Does your app collect or share any of the required user data types? **Yes**
- Is all user data encrypted in transit? **Yes**
- Do you provide a way for users to request that their data is deleted? **Yes**,
  by emailing rosariozx.dev@gmail.com (see the privacy policy). The data is then
  permanently deleted from the server (procedure: `server/README.md`). Removing a
  game or player in the app's owner tools only hides it from the scoreboard; the
  record stays on the server, visible only to the owner, until deleted on request
  or the group is deleted.

| Data type | Collected | Shared | Processed ephemerally | Required or optional | Purpose |
|---|---|---|---|---|---|
| Personal info → **Name** (player names) | Yes | No | No | Optional | App functionality |
| App activity → **Other in-app content** (buy-ins, chips, game results) | Yes | No | No | Optional | App functionality |
| Device or other IDs (random per-install id) | Yes | No | No | Optional | App functionality |

Note for reviewers / policy text: uploaded names and results are shown on the
group's scoreboard page, which is visible to anyone with its address (not indexed),
as described in the privacy policy. Collection happens only if the user joins a
group and leaves "Add to <group>" on for a game.

## 1.1.1 What's new

Introduces the whole group feature (users updating from 1.0 have never seen it).
Under 500 characters per language, so the same text works for Google Play.

**English**

> New: group records (optional). Join your poker group with a link from its
> owner, and settled games go onto a shared season scoreboard with standings,
> player stats and every night's results, right inside the app. Adding a player
> suggests your group's names so everyone uses the same spelling. Group owners
> get tools to manage seasons, games and players. Nothing is uploaded unless you
> join a group; ColorUp still works fully offline on your Wi-Fi.

**中文（简体）**

> 新功能：群组战绩（可选）。通过群主分享的链接加入你的牌局群组，结算后的牌局会进入共享的赛季记分板，在应用内即可查看排名、玩家统计和每晚的对局结果。添加玩家时会推荐群组里的名字，大家的拼写保持一致。群主可以管理赛季、对局和玩家。未加入群组时不会上传任何数据——ColorUp 依然可以在本地 Wi‑Fi 上完全离线使用。

## What's new (1.1.0)

**English**

> New: group records (optional). Join your game group with a link and add settled
> games to a shared scoreboard with season standings and player stats. Nothing is
> uploaded unless you join a group — ColorUp still works fully offline on your Wi-Fi.

**中文（简体）**

> 新功能：群组战绩（可选）。通过链接加入你的牌局群组，把已结算的牌局添加到共享记分板，查看赛季排名和玩家统计。未加入群组时不会上传任何数据——ColorUp 依然可以在本地 Wi‑Fi 上完全离线使用。
