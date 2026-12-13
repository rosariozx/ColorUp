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

## App Store — 简体中文 listing

**名称 (Name, ≤30):** ColorUp

**副标题 (Subtitle, ≤30):** 家庭德州扑克，秒速结算

**宣传文本 (Promotional text, ≤170):**

> 牌局散了——谁该付谁多少？录入每个人的筹码，ColorUp 秒算出最少的转账。现在还能和牌友一起记录整个赛季的战绩。

**关键词 (Keywords, ≤100, comma-separated, no spaces):**

```
扑克,德州扑克,结算,算账,筹码,记账,牌局,家庭扑克,买入,积分榜,记分,AA,分账,朋友局
```

**描述 (Description):**

> ColorUp 帮你在几秒内结算一场家庭扑克局。不用纸笔，不用计算器，也不用为谁该付谁多少钱争论。
>
> 开一个房间
> 主持人在手机上创建房间，设置每次买入的金额和筹码数。其他玩家扫二维码，用手机浏览器就能加入，无需安装应用，也无需注册。
>
> 记录买入与剩余筹码
> 每位玩家记下自己买入了几次、最后剩多少筹码；主持人也可以替大家录入。筹码总数对不上时，ColorUp 会提醒你差了多少。
>
> 一键结算
> 点“结算”，立即看到每个人的输赢，以及尽量少的转账方案：谁付给谁、付多少，清清楚楚。还有本局最大赢家、最惨一晚、买入最多等趣味统计，可以生成图片分享到群里。
>
> 群组战绩（可选）
> 固定牌友可以建立群组。加入后，结算的牌局会进入共享的赛季记分板：排名、胜率、连胜、每位玩家的走势和每晚的结果，都能在应用内查看。添加玩家时会推荐群组里的名字，大家的拼写保持一致。群主可以管理赛季、对局和玩家，合并重复的名字，或隐藏不想公开的玩家。
>
> 隐私与离线
> 不加入群组时，ColorUp 完全在你的本地 Wi‑Fi 上运行，不会上传任何数据，也不需要账号。加入群组后，只有你选择添加的牌局会上传，内容仅限玩家名字、买入次数、筹码数和输赢。
>
> 更多
> • 支持人民币、美元、欧元、英镑
> • 历史记录：随时回看以前的牌局
> • 中文和英文界面
>
> ColorUp 只是一个计算工具：它不提供下注、不经手资金，也不进行任何转账。

## App Store — English (U.S.) listing

**Name (≤30):** ColorUp

**Subtitle (≤30):** Settle home poker in seconds

**Promotional text (≤170):**

> Poker night's over — now who owes whom? Enter everyone's chips and ColorUp shows the fewest payments to settle up. Now with a season scoreboard for your crew.

**Keywords (≤100, comma-separated, no spaces):**

```
poker,settle,chips,buy-in,home game,payout,ledger,scoreboard,poker night,split,bankroll,tracker
```

**Description:**

> ColorUp settles a home poker game in seconds. No pen and paper, no calculator, no arguing about who owes whom.
>
> START A ROOM
> The host creates a room on their phone and sets the buy-in amount and chips. Everyone else scans a QR code and joins from their phone's browser. No app install and no sign-up for players.
>
> ENTER BUY-INS AND CHIPS
> Each player enters how many times they bought in and how many chips they finished with, or the host types it in for them. If the chip count doesn't add up, ColorUp tells you how far off it is.
>
> SETTLE WITH ONE TAP
> Tap Settle to see everyone's result and a short list of payments: who pays whom, and how much. Fun stats like Biggest winner, Rough night and Most buy-ins can be shared to your group chat as an image.
>
> GROUP RECORDS (OPTIONAL)
> Play with the same crew? Start a group. Settled games go onto a shared season scoreboard with standings, win rates, streaks, each player's trend and every night's results, all inside the app. Adding a player suggests your group's names so everyone uses the same spelling. Group owners can manage seasons, games and players, merge duplicate names, or hide players who'd rather not appear.
>
> PRIVATE AND OFFLINE
> Without a group, ColorUp runs entirely on your local Wi-Fi. Nothing is uploaded and no account is needed. In a group, only the games you choose to add are uploaded, and only player names, buy-ins, chips and results.
>
> ALSO
> • Dollar, euro, pound and yuan
> • History of past games
> • English and Chinese
>
> ColorUp is a calculator only. It does not take bets, hold money, or move funds.
