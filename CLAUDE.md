# ColorUp — working notes for Claude

## Workflow preferences

- **Executing implementation plans:** default to **subagent-driven-development** (fresh subagent per task + spec review + code-quality review between tasks). Do NOT ask which execution mode to use — just proceed with subagent-driven.
- **Commits:** direct to `main` is authorized for this project.
- **Quality gate every task:** `flutter analyze` must be 0 errors / 0 warnings, and `flutter test` must be fully green, before a task is considered done.
- **On-device builds: the USER drives Xcode builds.** Do NOT run `flutter build ios` / `flutter install` / `flutter run` on a device — those collide with the user's Xcode build over the shared `Runner` DerivedData `build.db` and fail with "database is locked." Just write + commit code and tell the user when to rebuild in Xcode. (`flutter analyze` / `flutter test` are fine — they don't touch iOS DerivedData.)
- **Visualize concepts with HTML.** When explaining UI/UX ideas, layouts, or design options, build a self-contained HTML mockup (via the brainstorming visual companion) rather than describing in prose. The user prefers seeing concepts.

## Project shape

- Flutter 3.44 / Dart 3.12 app. One phone hosts a poker session and runs an embedded `shelf` HTTP server bound to the LAN IP; other players join from any browser via QR over local WiFi. Optional group records sync settled games to a Cloudflare Worker + D1 server (`server/`); the user deploys it.
- Specs live in `docs/superpowers/specs/`, plans in `docs/superpowers/plans/`.
- i18n: host UI via `flutter_localizations` + ARB (`lib/l10n/`); player browser UI via `lib/services/web_i18n.dart` injected by the embedded server. English + Chinese Simplified.
- Settlement math is pure (`lib/services/settlement.dart`); the only mutator of room state is `lib/services/room_repository.dart` (mutex-guarded).
