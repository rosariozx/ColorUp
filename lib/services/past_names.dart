import '../models/room.dart';

/// Identity key for a name, matching the server's `playerKey` closely enough
/// for suggestions: full-width spaces to spaces, whitespace runs collapsed,
/// trimmed, lower-cased.
String nameKey(String name) => name
    .replaceAll('\u3000', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    .toLowerCase();

/// Names to offer when typing players in.
///
/// First those from [settled] games (newest first, as the store returns
/// them), most frequent first, ties by most recent game, up to [limit]. Then
/// the joined group's [groupNames] (most games first, as the server sends
/// them) fill in, up to [groupLimit] in total. A phone name the group knows
/// takes the group's spelling, so every host picks the same one. Names are
/// matched by [nameKey]; names in [exclude] are left out.
List<String> pastPlayerNames(
  List<Room> settled, {
  required Iterable<String> exclude,
  int limit = 8,
  List<String> groupNames = const <String>[],
  int groupLimit = 12,
}) {
  final Set<String> excluded = {for (final n in exclude) nameKey(n)};
  final Map<String, String> groupSpelling = <String, String>{};
  for (final String n in groupNames) {
    final String key = nameKey(n);
    if (key.isNotEmpty) groupSpelling.putIfAbsent(key, () => n.trim());
  }
  // Keys are inserted newest first, so their order breaks ties.
  final Map<String, String> spelling = <String, String>{};
  final Map<String, int> count = <String, int>{};
  for (final Room room in settled) {
    for (final p in room.players) {
      final String key = nameKey(p.name);
      if (key.isEmpty || excluded.contains(key)) continue;
      spelling.putIfAbsent(key, () => p.name);
      count[key] = (count[key] ?? 0) + 1;
    }
  }
  final List<String> recent = spelling.keys.toList();
  final List<String> ranked = List<String>.of(recent)
    ..sort((a, b) {
      final int byCount = count[b]!.compareTo(count[a]!);
      return byCount != 0
          ? byCount
          : recent.indexOf(a).compareTo(recent.indexOf(b));
    });
  final List<String> keys = ranked.take(limit).toList();
  final Set<String> taken = keys.toSet();
  for (final String key in groupSpelling.keys) {
    if (keys.length >= groupLimit) break;
    if (excluded.contains(key) || taken.contains(key)) continue;
    keys.add(key);
    taken.add(key);
  }
  return <String>[
    for (final String key in keys) groupSpelling[key] ?? spelling[key]!,
  ];
}
