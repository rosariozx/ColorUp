import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../format.dart';
import '../../models/room.dart';
import '../../services/group_api.dart';
import '../../theme/app_palette.dart';
import '../../widgets/buy_in_pill.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/group_ui.dart';
import 'owner_common.dart';
import 'owner_removed_games_screen.dart';

/// A game of the season on screen, parsed once per load.
class _Game {
  final String id;
  final String date;
  final DateTime? day;
  final List<OwnerGamePlayer> players; // best net first
  const _Game(this.id, this.date, this.day, this.players);

  int get buyIns =>
      players.fold<int>(0, (int s, OwnerGamePlayer p) => s + p.buyIns);
  int get movedCents => ownerMovedCents(players);
}

/// Games of a season (chips on top): a summary, the games by month (tap
/// for details and Remove), and a row leading to the removed games.
class OwnerGamesScreen extends ConsumerStatefulWidget {
  const OwnerGamesScreen({super.key});

  @override
  ConsumerState<OwnerGamesScreen> createState() => _OwnerGamesState();
}

class _OwnerGamesState extends ConsumerState<OwnerGamesScreen>
    with OwnerPage<OwnerGamesScreen> {
  bool _loading = true;
  bool _loadFailed = false;

  /// The season on screen, as the server confirmed it.
  String? _season;

  /// The season last asked for; Retry asks for it again.
  String? _requested;
  List<OwnerJson> _seasons = <OwnerJson>[];

  /// Newest first.
  List<_Game> _games = <_Game>[];
  int _removedCount = 0;
  CurrencySymbol _currency = CurrencySymbol.dollar;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Future<void> reload({String? season}) async {
    final String? want = season ?? _requested ?? _season;
    _requested = want;
    final List<OwnerResult> r = await Future.wait(<Future<OwnerResult>>[
      callOwner((a) => a.statsFor(season: want)),
      callOwner((a) => a.removedGames()),
    ]);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadFailed = r.any((x) => !x.ok);
      if (r[0].ok) {
        final OwnerJson s = r[0].map;
        final Object? sea = s['season'];
        _season = sea is Map ? sea['id'] as String? : want;
        _requested = _season;
        _seasons = ownerList(s['seasons']);
        _currency = ownerCurrency(s['group']);
        final AppLocalizations t = AppLocalizations.of(context);
        _games = _newestFirst(ownerList(s['games']), t.groupAnonPlayer);
      }
      if (r[1].ok) _removedCount = r[1].list.length;
    });
  }

  /// The server lists games oldest first; dates sort newest first and
  /// same-day games keep the later one on top.
  static List<_Game> _newestFirst(
      List<OwnerJson> raw, String Function(String n) anon) {
    final List<(int, _Game)> games = <(int, _Game)>[
      for (int i = 0; i < raw.length; i++)
        (
          i,
          _Game(
              '${raw[i]['id']}',
              '${raw[i]['date']}',
              ownerParseDate(raw[i]['date']),
              ownerGamePlayers(raw[i]['players'], anon: anon))
        ),
    ];
    games.sort((a, b) {
      final int byDate = b.$2.date.compareTo(a.$2.date);
      return byDate != 0 ? byDate : b.$1.compareTo(a.$1);
    });
    return <_Game>[for (final (int _, _Game g) in games) g];
  }

  Future<void> _remove(_Game g) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final bool ok = await confirmAction(context,
        title: t.groupRemoveGameTitle,
        body: t.groupRemoveGameBody,
        confirmLabel: t.groupRemoveConfirm);
    if (ok && mounted) await runOwnerAction((a) => a.deleteGame(g.id));
  }

  Future<void> _openRemoved() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => OwnerRemovedGamesScreen(currency: _currency)));
    if (mounted) await reload();
  }

  String _counts(AppLocalizations t, _Game g) =>
      '${t.groupGamePlayerCount(g.players.length)} · '
      '${t.groupGameBuyInCount(g.buyIns)}';

  Future<void> _openGame(_Game g) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final String moved = formatMoney(g.movedCents / 100, _currency);
    final bool? remove = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      builder: (_) => _GameSheet(
        game: g,
        currency: _currency,
        subtitle: '${_counts(t, g)} · ${t.groupGameChangedHands(moved)}',
      ),
    );
    if (remove == true && mounted) await _remove(g);
  }

  /// Month sections, newest first; malformed dates group under their text.
  List<Widget> _months(AppLocalizations t, String locale) {
    final List<Widget> out = <Widget>[];
    String? label;
    List<Widget> rows = <Widget>[];
    void flush() {
      if (label != null) {
        out
          ..add(SectionLabel(label))
          ..add(GroupCard(children: rows));
      }
    }

    for (final _Game g in _games) {
      final DateTime? d = g.day;
      final String l = d == null ? g.date : DateFormat.yMMMM(locale).format(d);
      if (l != label) {
        flush();
        label = l;
        rows = <Widget>[];
      }
      rows.add(_GameRow(
        key: ValueKey<String>('game-${g.id}'),
        game: g,
        locale: locale,
        title: _counts(t, g),
        currency: _currency,
        onTap: () => _openGame(g),
      ));
    }
    flush();
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final String locale = ownerLocale(context);
    return OwnerPageScaffold(
      title: t.groupGames,
      loading: _loading,
      children: <Widget>[
        if (_loadFailed) ...<Widget>[
          const SizedBox(height: 12),
          OwnerLoadFailedBanner(onRetry: reload),
        ],
        if (_seasons.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final OwnerJson s in _seasons)
                ChoiceChip(
                  key: ValueKey<String>('season-chip-${s['id']}'),
                  label: Text('${s['name']}'),
                  selected: s['id'] == _season,
                  onSelected: (_) => reload(season: '${s['id']}'),
                ),
            ],
          ),
        ],
        if (_games.isEmpty) ...<Widget>[
          SectionLabel(t.groupGames),
          InfoText(t.groupRemoveGameNone),
        ] else ...<Widget>[
          const SizedBox(height: 14),
          _Summary(games: _games, currency: _currency),
          ..._months(t, locale),
        ],
        if (_removedCount > 0) ...<Widget>[
          SectionLabel(t.groupRemovedLabel),
          GroupCard(children: <Widget>[
            NavRow(
              key: const ValueKey<String>('removed-games'),
              title: t.groupRemovedGamesSection,
              subtitle: t.groupRemovedGamesHint,
              trailingText: '$_removedCount',
              onTap: _openRemoved,
            ),
          ]),
        ],
      ],
    );
  }
}

/// Three equal tiles: games, money changed hands, players a night.
class _Summary extends StatelessWidget {
  final List<_Game> games;
  final CurrencySymbol currency;
  const _Summary({required this.games, required this.currency});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final int moved = games.fold<int>(0, (int s, _Game g) => s + g.movedCents);
    final int seats =
        games.fold<int>(0, (int s, _Game g) => s + g.players.length);
    final double avg = (seats / games.length * 10).round() / 10;
    final String avgText = avg == avg.truncateToDouble()
        ? '${avg.toInt()}'
        : avg.toStringAsFixed(1);
    return Row(
      children: <Widget>[
        _Tile(
            key: const ValueKey<String>('stat-games'),
            value: '${games.length}',
            label: t.groupGamesStatGames(games.length)),
        const SizedBox(width: 8),
        _Tile(
            key: const ValueKey<String>('stat-moved'),
            value: formatMoney(moved / 100, currency),
            label: t.groupGamesStatMoved),
        const SizedBox(width: 8),
        _Tile(
            key: const ValueKey<String>('stat-avg'),
            value: avgText,
            label: t.groupGamesStatAvgPlayers),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  final String value;
  final String label;
  const _Tile({super.key, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Column(
            children: <Widget>[
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value,
                    maxLines: 1,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 2),
              Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.muted, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable game row: date block, counts, then winner and loser.
class _GameRow extends StatelessWidget {
  final _Game game;
  final String locale;
  final String title;
  final CurrencySymbol currency;
  final VoidCallback onTap;
  const _GameRow({
    super.key,
    required this.game,
    required this.locale,
    required this.title,
    required this.currency,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    final DateTime? d = game.day;
    final OwnerGamePlayer? win = ownerTopWinner(game.players);
    final OwnerGamePlayer? loss = ownerTopLoser(game.players);
    const TextStyle small = TextStyle(fontSize: 13);
    // One spoken label for the whole row: full date, counts, then the
    // winner and loser by name (the ▲ ▼ arrows and "›" are left unspoken).
    final String spoken = <String>[
      if (d != null) DateFormat.MMMMEEEEd(locale).format(d),
      title,
      if (win != null) '${win.name} ${ownerSigned(win.netCents, currency)}',
      if (loss != null) '${loss.name} ${ownerSigned(loss.netCents, currency)}',
    ].join('. ');
    return Semantics(
      button: true,
      label: spoken,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 40,
                  child: Column(
                    children: <Widget>[
                      Text(d == null ? '' : d.day.toString().padLeft(2, '0'),
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                      Text(d == null ? '' : DateFormat.E(locale).format(d),
                          style: TextStyle(color: palette.muted, fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w500)),
                      if (win != null || loss != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 12,
                          children: <Widget>[
                            if (win != null)
                              Text(ownerWinnerText(win, currency),
                                  style: small.copyWith(color: palette.win)),
                            if (loss != null)
                              Text(ownerLoserText(loss, currency),
                                  style: small.copyWith(color: palette.loss)),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text('›', style: TextStyle(color: palette.muted, fontSize: 22)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Every player of a game, best first, and Remove. Pops `true` for Remove.
class _GameSheet extends StatelessWidget {
  final _Game game;
  final CurrencySymbol currency;
  final String subtitle;
  const _GameSheet(
      {required this.game, required this.currency, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    final DateTime? d = game.day;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
                d == null
                    ? game.date
                    : DateFormat.MMMMEEEEd(ownerLocale(context)).format(d),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(subtitle,
                style: TextStyle(color: palette.muted, fontSize: 13)),
            const SizedBox(height: 12),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: <Widget>[
                  for (final OwnerGamePlayer p in game.players)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: <Widget>[
                          // Name + pill take the free width; the amount is
                          // pinned to the right edge so the column lines up.
                          Expanded(
                            child: Row(
                              children: <Widget>[
                                Flexible(
                                  child: Text(p.name,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 15)),
                                ),
                                const SizedBox(width: 6),
                                BuyInPill(count: p.buyIns),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(ownerSigned(p.netCents, currency),
                              key: ValueKey<String>('net-${p.name}'),
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures()
                                  ],
                                  color: p.netCents > 0
                                      ? palette.win
                                      : p.netCents < 0
                                          ? palette.loss
                                          : palette.muted)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            PillButton(
              key: ValueKey<String>('remove-${game.id}'),
              label: t.groupGameRemoveFromScoreboard,
              kind: PillKind.danger,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    );
  }
}
