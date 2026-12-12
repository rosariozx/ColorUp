import '../models/room.dart';

/// Names to offer when typing players in: those from [settled] games (newest
/// first, as the store returns them), most frequent first, ties by most recent
/// game. Counted case-insensitively and shown in their newest spelling.
/// Names in [exclude] are left out.
List<String> pastPlayerNames(
  List<Room> settled, {
  required Iterable<String> exclude,
  int limit = 8,
}) {
  final Set<String> excluded = {for (final n in exclude) n.toLowerCase()};
  // Keys are inserted newest first, so their order breaks ties.
  final Map<String, String> spelling = <String, String>{};
  final Map<String, int> count = <String, int>{};
  for (final Room room in settled) {
    for (final p in room.players) {
      final String key = p.name.toLowerCase();
      if (excluded.contains(key)) continue;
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
  return [for (final String key in ranked.take(limit)) spelling[key]!];
}
