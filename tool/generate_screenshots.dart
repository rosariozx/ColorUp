// One-off App Store / Play screenshot generator. Renders real app screens with
// seeded data headlessly at iPhone 6.9" resolution (1320×2868), so the raw
// captures can be framed into marketing screenshots. Run explicitly:
//
//   flutter test tool/generate_screenshots.dart
//
// Outputs raw PNGs under build/shots/. A PIL step frames them (see shell steps).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show rootBundle, FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/models/player.dart';
import 'package:colorup/models/room.dart';
import 'package:colorup/models/transfer.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/providers/currency_provider.dart';
import 'package:colorup/providers/locale_provider.dart';
import 'package:colorup/services/currency_preference.dart';
import 'package:colorup/services/room_defaults.dart';
import 'package:colorup/services/room_store.dart';
import 'package:colorup/screens/hub_screen.dart';
import 'package:colorup/screens/history_screen.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:colorup/widgets/player_roster_row.dart';
import 'package:colorup/widgets/result_body.dart';
import 'package:colorup/widgets/your_numbers_form.dart';

// Relative to the package root (the cwd when run via `flutter test`).
const String _dir = 'build/shots';
// iPhone 6.9" = 1320×2868 px = 440×956 pt @ 3x.
const double _w = 440, _h = 956, _dpr = 3.0;

const RoomConfig _cfg = RoomConfig(
  startingAmount: 1000,
  chipsPerUnit: 50,
  currencySymbol: CurrencySymbol.dollar,
);

Player _p(String name, int buyIns, int chips) => Player(
      name: name,
      joinedAt: DateTime.utc(2026, 5, 30),
      submission: PlayerSubmission(
          buyInCount: buyIns, remainingChips: chips, submittedAt: DateTime.utc(2026, 5, 30)),
    );

// 5 players, conserved (total in 7000 = total remaining 7000).
Room _settledRoom(String code, {DateTime? settledAt}) {
  final r = Room(
    code: code,
    createdAt: DateTime.utc(2026, 5, 30),
    status: RoomStatus.settled,
    settledAt: settledAt ?? DateTime.utc(2026, 5, 30),
    config: _cfg,
    players: <Player>[
      _p('Alice', 1, 3000), // +$40
      _p('Sam', 1, 1800), //   +$16
      _p('Priya', 1, 600), //  -$8
      _p('Marcus', 2, 800), // -$24
      _p('Leo', 2, 800), //    -$24
    ],
  );
  r.settlement = const Settlement(transfers: <Transfer>[
    Transfer(from: 'Marcus', to: 'Alice', amount: 24),
    Transfer(from: 'Leo', to: 'Alice', amount: 16),
    Transfer(from: 'Leo', to: 'Sam', amount: 8),
    Transfer(from: 'Priya', to: 'Sam', amount: 8),
  ]);
  return r;
}

class _ShotStore implements RoomStore {
  final List<Room> rooms;
  _ShotStore(this.rooms);
  @override
  Future<Room?> loadActiveRoom() async => null;
  @override
  Future<List<Room>> loadSettledRooms() async => rooms;
  @override
  Future<void> saveRoom(Room room) async {}
  @override
  Future<void> markSettled(Room room) async {}
  @override
  Future<void> deleteRoom(String id) async {}
  @override
  Future<void> migrateLegacy() async {}
  @override
  Future<Set<String>> openRoomCodes() async => <String>{};
}

Future<void> _shoot(WidgetTester tester, Widget app, String name) async {
  tester.view.physicalSize = const Size(_w * _dpr, _h * _dpr);
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key: key, child: app));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: _dpr);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    final f = File('$_dir/$name.png')..parent.createSync(recursive: true);
    f.writeAsBytesSync(data!.buffer.asUint8List());
  });
  expect(File('$_dir/$name.png').existsSync(), isTrue);
}

MaterialApp _wrap(Widget home) => MaterialApp(
      theme: AppTheme.light,
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );

Future<void> _loadFonts() async {
  final Map<String, List<String>> fams = <String, List<String>>{
    'PlusJakartaSans': <String>['assets/fonts/PlusJakartaSans-wght.ttf'],
    'Inter': <String>['assets/fonts/Inter-opsz-wght.ttf'],
    'DMMono': <String>['assets/fonts/DMMono-Regular.ttf', 'assets/fonts/DMMono-Medium.ttf'],
    // Default family fallback so unstyled Text renders real glyphs, not tofu.
    'Roboto': <String>['assets/fonts/Inter-opsz-wght.ttf'],
    // Icon glyphs (✓, chevrons).
    'MaterialIcons': <String>['fonts/MaterialIcons-Regular.otf'],
  };
  for (final MapEntry<String, List<String>> e in fams.entries) {
    try {
      final FontLoader l = FontLoader(e.key);
      for (final String p in e.value) {
        l.addFont(rootBundle.load(p));
      }
      await l.load();
    } catch (_) {}
  }
  // Best-effort emoji (🏆 💸 🪙) from the system font.
  for (final String path in <String>[
    '/System/Library/Fonts/Apple Color Emoji.ttc',
  ]) {
    final File f = File(path);
    if (f.existsSync()) {
      final FontLoader l = FontLoader('Apple Color Emoji')
        ..addFont(Future<ByteData>.value(
            ByteData.view(f.readAsBytesSync().buffer)));
      try {
        await l.load();
      } catch (_) {}
    }
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('01 result', (tester) async {
    await _shoot(
      tester,
      _wrap(Scaffold(
        appBar: AppBar(title: const Text('Settlement results')),
        body: SingleChildScrollView(child: ResultBody(room: _settledRoom('1234'))),
      )),
      '01_result',
    );
  });

  testWidgets('02 add-player + roster', (tester) async {
    await _shoot(
      tester,
      _wrap(Scaffold(
        appBar: AppBar(title: const Text('ColorUp')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const YourNumbersForm(
                config: _cfg,
                initialName: 'Nina',
                initialChips: 2600,
                submitLabel: 'Add to roster',
                onSubmit: _noop,
              ),
              const SizedBox(height: 20),
              const Text('Players (2)',
                  style: TextStyle(fontFamily: 'PlusJakartaSans', fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 6),
              Card(
                margin: EdgeInsets.zero,
                child: Column(children: <Widget>[
                  PlayerRosterRow(player: _p('Alex', 1, 1400), config: _cfg, isHost: true, onEdit: _noop2, onRemove: _noop2),
                  const Divider(height: 1),
                  PlayerRosterRow(player: _p('Ben', 3, 1200), config: _cfg, onEdit: _noop2, onRemove: _noop2),
                ]),
              ),
            ],
          ),
        ),
      )),
      '02_addplayer',
    );
  });

  testWidgets('03 history', (tester) async {
    final store = _ShotStore(<Room>[
      _settledRoom('1234', settledAt: DateTime.utc(2026, 5, 30)),
      _settledRoom('8821', settledAt: DateTime.utc(2026, 5, 24)),
      _settledRoom('4477', settledAt: DateTime.utc(2026, 5, 17)),
      _settledRoom('0192', settledAt: DateTime.utc(2026, 5, 9)),
    ]);
    await _shoot(
      tester,
      ProviderScope(
        overrides: <Override>[roomStoreProvider.overrideWithValue(store)],
        child: _wrap(const HistoryScreen()),
      ),
      '03_history',
    );
  });

  testWidgets('04 hub', (tester) async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await _shoot(
      tester,
      ProviderScope(
        overrides: <Override>[
          localeProvider.overrideWith((_) => LocaleNotifier(prefs)),
          roomDefaultsProvider.overrideWithValue(RoomDefaults(prefs)),
          deviceCountryProvider.overrideWithValue('US'),
          currencyPreferenceProvider
              .overrideWith(() => CurrencyPreferenceNotifier(CurrencyPreference(prefs))),
        ],
        child: _wrap(const HubScreen()),
      ),
      '04_hub',
    );
  });
}

void _noop(String a, int b, int c) {}
void _noop2() {}
