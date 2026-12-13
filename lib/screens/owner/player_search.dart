import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../widgets/group_ui.dart';
import 'owner_common.dart';

/// How many players show before the owner types a search.
const int kPlayersTop = 5;

int playerGames(OwnerJson p) => (p['games'] as num?)?.toInt() ?? 0;

/// Players not hidden by the owner, most games first, then by name.
List<OwnerJson> visiblePlayers(List<OwnerJson> players) {
  final List<OwnerJson> v = players.where((p) => p['hidden'] == null).toList();
  v.sort((a, b) {
    final int byGames = playerGames(b).compareTo(playerGames(a));
    if (byGames != 0) return byGames;
    return '${a['name']}'.toLowerCase().compareTo('${b['name']}'.toLowerCase());
  });
  return v;
}

/// [players] filtered by [query]: a trimmed, case-insensitive substring of
/// the name. An empty query gives the first [top] players, or all of them
/// when [top] is null.
List<OwnerJson> searchPlayers(List<OwnerJson> players, String query,
    {int? top = kPlayersTop}) {
  final String q = query.trim().toLowerCase();
  if (q.isEmpty) {
    return top == null
        ? List<OwnerJson>.of(players)
        : players.take(top).toList();
  }
  return players
      .where((p) => '${p['name']}'.toLowerCase().contains(q))
      .toList();
}

/// The scoreboard's player palette (server/src/stats.ts PALETTE), so an
/// owner-tools icon matches the player's colour on the web scoreboard.
const List<Color> kPlayerPalette = <Color>[
  Color(0xFF5B5BD6),
  Color(0xFF0E9F9B),
  Color(0xFFD97706),
  Color(0xFFDB2777),
  Color(0xFF0284C7),
  Color(0xFF7C3AED),
  Color(0xFF65A30D),
  Color(0xFFDC2626),
];

/// Parses the server's `#RRGGBB` colour; null when missing or malformed.
Color? parsePlayerColor(Object? hex) {
  if (hex is! String) return null;
  final RegExpMatch? m = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(hex);
  return m == null ? null : Color(0xFF000000 | int.parse(m[1]!, radix: 16));
}

/// The player's scoreboard colour, or a stable pick from [kPlayerPalette]
/// by name when the server sent none.
Color playerColor(OwnerJson p) =>
    parsePlayerColor(p['color']) ?? fallbackPlayerColor('${p['name']}');

Color fallbackPlayerColor(String name) {
  final int sum =
      name.trim().toLowerCase().codeUnits.fold<int>(0, (a, b) => a + b);
  return kPlayerPalette[sum % kPlayerPalette.length];
}

/// First letter of [name] on a circle in [color] (the player's scoreboard
/// colour; a stable palette pick by name when null).
class PlayerAvatar extends StatelessWidget {
  final String name;
  final double radius;
  final Color? color;
  const PlayerAvatar(this.name, {super.key, this.radius = 16, this.color});

  @override
  Widget build(BuildContext context) {
    final String trimmed = name.trim();
    final Color c = color ?? fallbackPlayerColor(name);
    return CircleAvatar(
      radius: radius,
      backgroundColor: c.withValues(alpha: 0.16),
      child: Text(
        trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase(),
        style: TextStyle(
            color: c, fontWeight: FontWeight.w700, fontSize: radius * 0.9),
      ),
    );
  }
}

/// Search field plus a card of player rows (avatar, name, games, ›).
/// Shows the first [top] players (all when null) until the owner types;
/// then every match.
/// Rows are keyed `$rowKeyPrefix<player key>`.
class PlayerSearchList extends StatefulWidget {
  /// Already filtered to the offerable players, in display order.
  final List<OwnerJson> players;
  final ValueChanged<OwnerJson> onPick;
  final Key searchKey;
  final String rowKeyPrefix;

  /// Shown instead of the list when [players] is empty.
  final String emptyText;

  /// Label above the unfiltered list (no label while searching).
  final String? topLabel;

  /// How many players show before a search; null shows everyone.
  final int? top;

  const PlayerSearchList({
    super.key,
    required this.players,
    required this.onPick,
    required this.searchKey,
    required this.rowKeyPrefix,
    required this.emptyText,
    this.topLabel,
    this.top = kPlayersTop,
  });

  @override
  State<PlayerSearchList> createState() => _PlayerSearchListState();
}

class _PlayerSearchListState extends State<PlayerSearchList> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final int total = widget.players.length;
    final bool searching = _query.trim().isNotEmpty;
    final List<OwnerJson> shown =
        searchPlayers(widget.players, _query, top: widget.top);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SizedBox(height: 12),
        TextField(
          key: widget.searchKey,
          onChanged: (v) => setState(() => _query = v),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: t.groupPlayersSearch(total),
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        if (total == 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: InfoText(widget.emptyText),
          )
        else if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: InfoText(t.groupPlayersNoMatch),
          )
        else ...<Widget>[
          if (!searching && widget.topLabel != null)
            SectionLabel(widget.topLabel!)
          else
            const SizedBox(height: 12),
          GroupCard(children: <Widget>[
            for (final OwnerJson p in shown)
              NavRow(
                key: ValueKey<String>('${widget.rowKeyPrefix}${p['key']}'),
                leading: PlayerAvatar('${p['name']}', color: playerColor(p)),
                title: '${p['name']}',
                subtitle: t.groupPlayerGames(playerGames(p)),
                onTap: () => widget.onPick(p),
              ),
          ]),
          if (!searching && total > shown.length)
            InfoText(t.groupPlayersShowingTop(shown.length, total)),
        ],
      ],
    );
  }
}
