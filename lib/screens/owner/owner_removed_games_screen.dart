import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/room.dart';
import '../../services/group_api.dart';
import '../../widgets/group_ui.dart';
import 'owner_common.dart';

/// Games removed from the scoreboard, each with Restore.
class OwnerRemovedGamesScreen extends ConsumerStatefulWidget {
  /// The group's currency, for the winner's amount.
  final CurrencySymbol currency;
  const OwnerRemovedGamesScreen({super.key, required this.currency});

  @override
  ConsumerState<OwnerRemovedGamesScreen> createState() =>
      _OwnerRemovedGamesState();
}

class _OwnerRemovedGamesState extends ConsumerState<OwnerRemovedGamesScreen>
    with OwnerPage<OwnerRemovedGamesScreen> {
  bool _loading = true;
  bool _loadFailed = false;
  final Set<String> _restoring = <String>{};
  List<OwnerJson> _removed = <OwnerJson>[];

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Future<void> reload() async {
    final OwnerResult r = await callOwner((a) => a.removedGames());
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadFailed = !r.ok;
      if (r.ok) _removed = r.list;
    });
  }

  Future<void> _restore(String id) async {
    if (!_restoring.add(id)) return;
    setState(() {});
    await runOwnerAction((a) => a.restoreGame(id));
    if (mounted) setState(() => _restoring.remove(id));
  }

  String _title(OwnerJson g, String locale) {
    final DateTime? d = ownerParseDate(g['date']);
    return d == null ? '${g['date']}' : DateFormat.yMMMMEEEEd(locale).format(d);
  }

  /// `{n} players · ▲ {winner} +$64.00`, or the names without a winner.
  String _subtitle(AppLocalizations t, OwnerJson g) {
    final List<OwnerGamePlayer> players =
        ownerGamePlayers(g['players'], anon: t.groupAnonPlayer);
    final OwnerGamePlayer? win = ownerTopWinner(players);
    final String rest = win != null
        ? ownerWinnerText(win, widget.currency)
        : players.map((p) => p.name).join(', ');
    final String count = t.groupGamePlayerCount(players.length);
    return rest.isEmpty ? count : '$count · $rest';
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final String locale = ownerLocale(context);
    return OwnerPageScaffold(
      title: t.groupRemovedGamesSection,
      loading: _loading,
      children: <Widget>[
        if (_loadFailed) ...<Widget>[
          const SizedBox(height: 12),
          OwnerLoadFailedBanner(onRetry: reload),
        ],
        const SizedBox(height: 12),
        if (_removed.isEmpty)
          InfoText(t.groupRemovedNone)
        else ...<Widget>[
          GroupCard(children: <Widget>[
            for (final OwnerJson g in _removed)
              ActionRow(
                title: _title(g, locale),
                subtitle: _subtitle(t, g),
                trailing: PillButton(
                  key: ValueKey<String>('restore-${g['id']}'),
                  label: t.groupRestore,
                  onPressed: _restoring.contains('${g['id']}')
                      ? null
                      : () => _restore('${g['id']}'),
                ),
              ),
          ]),
          InfoText(t.groupRestoreNote),
        ],
      ],
    );
  }
}
