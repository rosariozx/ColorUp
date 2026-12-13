import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/group_api.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/group_ui.dart';
import 'owner_common.dart';

/// Games of a season (chips on top) with Remove (confirmed), and the
/// removed games with Restore.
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
  final Set<String> _restoring = <String>{};
  List<OwnerJson> _seasons = <OwnerJson>[];
  List<OwnerJson> _games = <OwnerJson>[];
  List<OwnerJson> _removed = <OwnerJson>[];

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
        _games = ownerList(s['games']);
      }
      if (r[1].ok) _removed = r[1].list;
    });
  }

  Future<void> _remove(OwnerJson g) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final bool ok = await confirmAction(context,
        title: t.groupRemoveGameTitle,
        body: t.groupRemoveGameBody,
        confirmLabel: t.groupRemoveConfirm);
    if (ok && mounted) await runOwnerAction((a) => a.deleteGame('${g['id']}'));
  }

  Future<void> _restore(String id) async {
    if (!_restoring.add(id)) return;
    setState(() {});
    await runOwnerAction((a) => a.restoreGame(id));
    if (mounted) setState(() => _restoring.remove(id));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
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
        SectionLabel(t.groupGames),
        if (_games.isEmpty)
          InfoText(t.groupRemoveGameNone)
        else
          GroupCard(children: <Widget>[
            for (final OwnerJson g in _games)
              ActionRow(
                key: ValueKey<String>('game-${g['id']}'),
                title: '${g['date']}',
                subtitle: ownerNames(g['players']),
                trailing: PillButton(
                  key: ValueKey<String>('remove-${g['id']}'),
                  label: t.groupRemoveConfirm,
                  kind: PillKind.danger,
                  onPressed: () => _remove(g),
                ),
              ),
          ]),
        SectionLabel(t.groupRemovedGamesSection),
        if (_removed.isEmpty)
          InfoText(t.groupRemovedNone)
        else ...<Widget>[
          GroupCard(children: <Widget>[
            for (final OwnerJson g in _removed)
              ActionRow(
                title: '${g['date']}',
                subtitle: ownerNames(g['players']),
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
