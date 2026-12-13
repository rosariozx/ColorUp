import 'dart:async';
import 'dart:convert';

import 'package:colorup/screens/owner/owner_rebind_screen.dart';
import 'package:colorup/services/group_settings.dart';
import 'package:colorup/widgets/group_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../services/_group_fixtures.dart';
import '_group_test_env.dart';

void main() {
  Future<GroupTestEnv> withElsewhere() async {
    final env = await groupTestEnv(owner: true);
    env.store.rooms['h1'] = game('h1');
    await env.settings.setStates(
        <String, GameState>{'h1': const GameState('hostedElsewhere', 0)});
    return env;
  }

  testWidgets('nothing hosted elsewhere shows the empty note', (tester) async {
    await pumpOwner(tester, const OwnerRebindScreen());
    expect(find.text('No games are hosted on another phone.'), findsOneWidget);
  });

  testWidgets('rebind sends this deviceId, clears state and syncs',
      (tester) async {
    final env = await withElsewhere();
    await pumpOwner(tester, const OwnerRebindScreen(), env: env);
    final pill = find.byKey(const ValueKey<String>('rebind-h1'));
    expect(tester.widget<PillButton>(pill).kind, PillKind.tinted);
    await tester.tap(pill);
    await tester.pumpAndSettle();
    final r = env.requests.firstWhere((r) => r.url.path.endsWith('/rebind'));
    expect(jsonDecode(r.body),
        <String, Object?>{'deviceId': env.settings.deviceId});
    expect(env.settings.states, isEmpty);
    expect(
        env.requests
            .any((r) => r.method == 'PUT' && r.url.path.endsWith('/games/h1')),
        isTrue);
    expect(find.byKey(const ValueKey<String>('rebind-h1')), findsNothing);
  });

  testWidgets('rebind failure shows a message and keeps the game',
      (tester) async {
    final env = await withElsewhere();
    env.failing['POST /games/h1/rebind'] = 500;
    await pumpOwner(tester, const OwnerRebindScreen(), env: env);
    await tester.tap(find.byKey(const ValueKey<String>('rebind-h1')));
    await tester.pumpAndSettle();
    expect(find.text(groupFailText), findsOneWidget);
    expect(env.settings.states, isNotEmpty);
    expect(find.byKey(const ValueKey<String>('rebind-h1')), findsOneWidget);
  });

  testWidgets('Rebind ignores taps while the request is in flight',
      (tester) async {
    final env = await withElsewhere();
    await pumpOwner(tester, const OwnerRebindScreen(), env: env);
    final hold = env.holds['POST /games/h1/rebind'] = Completer<void>();
    await tester.tap(find.byKey(const ValueKey<String>('rebind-h1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('rebind-h1')));
    await tester.pump();
    hold.complete();
    await tester.pumpAndSettle();
    expect(env.calls.where((c) => c == 'POST /games/h1/rebind').length, 1);
  });
}
