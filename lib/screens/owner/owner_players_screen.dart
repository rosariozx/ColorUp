import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/group_api.dart';
import '../../theme/app_palette.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/group_ui.dart';
import 'owner_common.dart';
import 'player_search.dart';

enum _PlayerAction { merge, anonymise, remove }

/// Searchable players list. Tapping a player opens a sheet to merge,
/// anonymise or remove them; below are hidden players and merged names.
/// Hidden players are never offered in the list, the actions or the merge
/// picker.
class OwnerPlayersScreen extends ConsumerStatefulWidget {
  const OwnerPlayersScreen({super.key});

  @override
  ConsumerState<OwnerPlayersScreen> createState() => _OwnerPlayersState();
}

class _OwnerPlayersState extends ConsumerState<OwnerPlayersScreen>
    with OwnerPage<OwnerPlayersScreen> {
  bool _loading = true;
  bool _loadFailed = false;
  bool _busy = false;
  List<OwnerJson> _players = <OwnerJson>[];
  List<OwnerJson> _aliases = <OwnerJson>[];

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Future<void> reload() async {
    final List<OwnerResult> r = await Future.wait(<Future<OwnerResult>>[
      callOwner((a) => a.players()),
      callOwner((a) => a.aliases()),
    ]);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadFailed = r.any((x) => !x.ok);
      if (r[0].ok) _players = r[0].list;
      if (r[1].ok) _aliases = r[1].list;
    });
  }

  List<OwnerJson> get _visible => visiblePlayers(_players);

  /// Still offered: present and not hidden as of the last load.
  bool _offered(String key) =>
      _players.any((p) => p['key'] == key && p['hidden'] == null);

  String _nameOf(String key) {
    for (final OwnerJson p in _players) {
      if (p['key'] == key) return '${p['name']}';
    }
    return key;
  }

  /// Bottom sheet at most 70% of the screen height.
  Future<R?> _sheet<R>(WidgetBuilder builder) => showModalBottomSheet<R>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        builder: (ctx) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              18, 0, 18, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: builder(ctx),
        ),
      );

  Future<void> _openPlayer(OwnerJson p) async {
    if (_busy) return;
    final AppLocalizations t = AppLocalizations.of(context);
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    final String name = '${p['name']}';
    final _PlayerAction? action = await _sheet<_PlayerAction>((ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(children: <Widget>[
              PlayerAvatar(name, radius: 22, color: playerColor(p)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(name,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    Text(t.groupPlayerGames(playerGames(p)),
                        style: TextStyle(color: palette.muted, fontSize: 13)),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: 16),
            GroupCard(children: <Widget>[
              NavRow(
                key: const ValueKey<String>('merge-player'),
                title: t.groupPlayerMergeInto,
                onTap: () => Navigator.pop(ctx, _PlayerAction.merge),
              ),
              NavRow(
                key: const ValueKey<String>('anonymise-player'),
                title: t.groupPlayerAnonymise,
                onTap: () => Navigator.pop(ctx, _PlayerAction.anonymise),
              ),
              NavRow(
                key: const ValueKey<String>('remove-player'),
                title: t.groupPlayerRemoveFromScoreboard,
                titleColor: palette.loss,
                onTap: () => Navigator.pop(ctx, _PlayerAction.remove),
              ),
            ]),
          ],
        ));
    if (action == null || !mounted) return;
    final String key = '${p['key']}';
    if (!_offered(key)) return;
    switch (action) {
      case _PlayerAction.merge:
        await _merge(key, name);
      case _PlayerAction.anonymise:
        await _hide(key, name, 'anonymise');
      case _PlayerAction.remove:
        await _hide(key, name, 'remove');
    }
  }

  Future<void> _merge(String from, String fromName) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final List<OwnerJson> others =
        _visible.where((p) => p['key'] != from).toList();
    final OwnerJson? into = await _sheet<OwnerJson>((ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(t.groupMergePickTitle(fromName),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            PlayerSearchList(
              players: others,
              searchKey: const ValueKey<String>('merge-search'),
              rowKeyPrefix: 'merge-to-',
              emptyText: t.groupMergeNoOthers,
              onPick: (p) => Navigator.pop(ctx, p),
            ),
          ],
        ));
    if (into == null || !mounted) return;
    final String to = '${into['key']}';
    final String toName = '${into['name']}';
    final bool ok = await confirmAction(context,
        title: t.groupMergeConfirmTitle(fromName, toName),
        body: t.groupMergeConfirmBody(toName),
        confirmLabel: t.groupMergeButton);
    if (!ok || !mounted || !_offered(from) || !_offered(to)) return;
    await _run((a) => a.addAlias(from, to));
  }

  Future<void> _hide(String key, String name, String mode) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final bool remove = mode == 'remove';
    final bool ok = await confirmAction(context,
        title: remove
            ? t.groupPlayerRemoveTitle(name)
            : t.groupPlayerAnonymiseTitle(name),
        body: remove ? t.groupPlayerRemoveBody : t.groupPlayerAnonymiseBody,
        confirmLabel: remove ? t.groupPlayerRemove : t.groupPlayerAnonymise);
    if (!ok || !mounted || !_offered(key)) return;
    await _run((a) => a.hidePlayer(key, mode));
  }

  /// One action at a time.
  Future<void> _run(Future<OwnerResult> Function(GroupApi api) call) async {
    if (_busy) return;
    _busy = true;
    try {
      await runOwnerAction(call);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final List<OwnerJson> hidden =
        _players.where((p) => p['hidden'] != null).toList();
    return OwnerPageScaffold(
      title: t.groupPlayers,
      loading: _loading,
      children: <Widget>[
        if (_loadFailed) ...<Widget>[
          const SizedBox(height: 12),
          OwnerLoadFailedBanner(onRetry: reload),
        ],
        PlayerSearchList(
          key: const ValueKey<String>('players-list'),
          players: _visible,
          searchKey: const ValueKey<String>('player-search'),
          rowKeyPrefix: 'player-',
          emptyText: t.groupPlayersNone,
          topLabel: t.groupPlayersMostGames,
          top: null,
          onPick: _openPlayer,
        ),
        SectionLabel(t.groupHiddenSection),
        if (hidden.isEmpty)
          InfoText(t.groupHiddenNone)
        else
          GroupCard(children: <Widget>[
            for (final OwnerJson p in hidden)
              ActionRow(
                key: ValueKey<String>('hidden-${p['key']}'),
                title: '${p['name']}',
                tag: p['hidden'] == 'remove'
                    ? t.groupHiddenRemoved
                    : t.groupHiddenAnonymised,
                trailing: PillButton(
                  key: ValueKey<String>('unhide-${p['key']}'),
                  label: t.groupShowAgain,
                  onPressed: () => _run((a) => a.unhidePlayer('${p['key']}')),
                ),
              ),
          ]),
        if (_aliases.isNotEmpty) ...<Widget>[
          SectionLabel(t.groupMergedNames),
          GroupCard(children: <Widget>[
            for (final OwnerJson a in _aliases)
              ActionRow(
                title: '${a['from']} → ${_nameOf('${a['to']}')}',
                trailing: PillButton(
                  key: ValueKey<String>('undo-${a['from']}'),
                  label: t.groupMergeUndo,
                  onPressed: () =>
                      _run((api) => api.deleteAlias('${a['from']}')),
                ),
              ),
          ]),
        ],
        InfoText(t.groupMergeHiddenNote),
      ],
    );
  }
}
