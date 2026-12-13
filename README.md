# ColorUp

**Settle a home poker game in seconds.** When the night's done, ColorUp works out exactly who pays whom — with the fewest transfers — so nobody's stuck doing napkin math at 2am.

![ColorUp](store/colorup_feature_1024x500.png)

Players join from any phone's **browser** over your local WiFi (scan a QR — nothing to install), enter their buy-ins and remaining chips, and the host taps **Settle**. No accounts, no data collected — everything runs on your phone and your local network (unless you opt into [group records](#group-records-optional)).

> Not a gambling app. ColorUp doesn't take bets, hold money, or move any funds. It's a calculator that tallies chips after a real-world game.

## Features

- **Exact-minimum settlement** — the fewest payments to clear the whole table
- **Browser-based join** — guests scan a QR and play from their own phone; no install
- **Host-enters-for-anyone** — key in chips for players who left early, no limit (including 0 buy-ins for gifted chips)
- **Any currency**, any chips-to-money rate
- **Shareable results image** straight to the group chat
- **History** of past game nights, stored on-device
- **Persistence** — a game survives backgrounding or a force-quit
- Light/dark themes · English + 中文

## How it works

1. **Create a room** and set your chip values (chips per buy-in + buy-in price).
2. **Players join** by scanning the QR over the same WiFi and enter their numbers — or the host adds everyone manually.
3. **Settle** — ColorUp computes the minimal set of transfers and shows who pays whom.

The host phone runs a small embedded HTTP server bound to its LAN IP; player devices hit it directly over WiFi. Without a group, nothing leaves your local network.

## Tech

- **Flutter** (Dart) — Material 3, custom "Clean Slate" theme
- **Riverpod** for state, **GoRouter** for navigation
- **`shelf`** embedded HTTP server for the player web UI (plain HTML/CSS/JS)
- Pure-function settlement solver (`lib/services/settlement.dart`); mutex-guarded `RoomRepository`; file-per-room JSON persistence

## Run it

```bash
flutter pub get
flutter run          # pick a device/emulator
flutter test         # unit + widget tests
flutter analyze      # lints
```

Build for release:

```bash
flutter build appbundle --release   # Android (needs android/key.properties)
flutter build ios --release         # iOS (open Runner.xcworkspace to archive)
```

## Group records (optional)

A host can join a game group with a link and add settled games to a shared scoreboard (season standings, player stats, owner tools). It is off unless you join a group, and each game has its own "Add to <group>" switch. The scoreboard runs on a small Cloudflare Worker + D1 database you deploy yourself; see [server/README.md](server/README.md) for setup.

## Privacy

No accounts, no analytics, no ads. Game data lives on your device; guest entries travel only over your local WiFi to the host. Nothing is uploaded unless a host joins a group and adds games to it. See the [privacy policy](https://rosariozx.github.io/ColorUp/privacy.html).

## License

[MIT](LICENSE) © 2026 William Chen
