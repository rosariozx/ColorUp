import 'package:colorup/services/group_link.dart';
import 'package:colorup/services/group_settings.dart';
import 'package:colorup/services/group_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '_group_fixtures.dart';

void main() {
  late GroupSettings settings;
  final link = GroupLink(
      base: Uri.parse('https://x.test'), slug: 's', key: 'k', isOwner: false);
  final joined = DateTime.utc(2026, 12, 1);

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    settings = GroupSettings(await SharedPreferences.getInstance());
  });

  Future<void> join() =>
      settings.join(link, groupName: 'Arrowfest', now: joined);

  test('not joined: nothing is eligible or marked', () {
    final s = GroupStatus.of(settings);
    final r = game('g1', addToGroup: true);
    expect(s.isJoined, isFalse);
    expect(s.isEligible(r), isFalse);
    expect(s.markFor(r), GameMark.none);
  });

  test('eligibility follows addToGroup, else settledAt vs joinedAt', () async {
    await join();
    final s = GroupStatus.of(settings);
    expect(s.groupName, 'Arrowfest');
    expect(s.isEligible(game('a', settledAt: DateTime.utc(2026, 12, 2))),
        isTrue);
    expect(s.isEligible(game('b', settledAt: DateTime.utc(2026, 11, 30))),
        isFalse);
    expect(
        s.isEligible(game('c', addToGroup: true, settledAt: DateTime.utc(2020))),
        isTrue);
    expect(s.isEligible(game('d', addToGroup: false)), isFalse);
  });

  test('pending until uploaded at the current revision', () async {
    await join();
    final r = game('g1', revision: 2);
    expect(GroupStatus.of(settings).markFor(r), GameMark.pending);
    await settings.setUploaded(<String, int>{'g1': 1});
    expect(GroupStatus.of(settings).markFor(r), GameMark.pending);
    await settings.setUploaded(<String, int>{'g1': 2});
    final s = GroupStatus.of(settings);
    expect(s.markFor(r), GameMark.none);
    expect(s.isUploaded(r), isTrue);
    expect(s.isUploaded(game('other')), isFalse);
  });

  test('hostedElsewhere / invalid marks, stale states ignored', () async {
    await join();
    await settings.setStates(<String, GameState>{
      'h': const GameState('hostedElsewhere', 1),
      'i': const GameState('invalid', 1),
    });
    final s = GroupStatus.of(settings);
    expect(s.markFor(game('h', revision: 1)), GameMark.hostedElsewhere);
    expect(s.markFor(game('i', revision: 1)), GameMark.invalid);
    // The game moved past the recorded revision: pending again.
    expect(s.markFor(game('h', revision: 2)), GameMark.pending);
  });

  test('ineligible game shows no mark even with a state', () async {
    await join();
    await settings.setStates(
        <String, GameState>{'h': const GameState('invalid', 0)});
    expect(GroupStatus.of(settings).markFor(game('h', addToGroup: false)),
        GameMark.none);
  });
}
