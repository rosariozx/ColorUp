import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/group_api.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/group_ui.dart';
import 'owner_common.dart';

/// Merge names, remove/anonymise a player, hidden players and merges.
/// Interim page with the 1.1.0 pickers; replaced by the searchable players
/// list.
class OwnerPlayersScreen extends ConsumerStatefulWidget {
  const OwnerPlayersScreen({super.key});

  @override
  ConsumerState<OwnerPlayersScreen> createState() => _OwnerPlayersState();
}

class _OwnerPlayersState extends ConsumerState<OwnerPlayersScreen>
    with OwnerPage<OwnerPlayersScreen> {
  bool _loading = true;
  bool _loadFailed = false;
  List<OwnerJson> _players = <OwnerJson>[];
  List<OwnerJson> _aliases = <OwnerJson>[];
  String? _mergeFrom, _mergeTo, _hideKey;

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
      if (_mergeFrom != null && !_selectable(_mergeFrom!)) _mergeFrom = null;
      if (_mergeTo != null && !_selectable(_mergeTo!)) _mergeTo = null;
      if (_hideKey != null && !_selectable(_hideKey!)) _hideKey = null;
    });
  }

  /// A picker selection survives a reload only while it is still offered.
  bool _selectable(String key) =>
      _players.any((p) => p['key'] == key && p['hidden'] == null);

  String _nameOf(String key) {
    for (final OwnerJson p in _players) {
      if (p['key'] == key) return '${p['name']}';
    }
    return key;
  }

  Future<void> _merge() async {
    final String from = _mergeFrom!, to = _mergeTo!;
    if (await runOwnerAction((a) => a.addAlias(from, to)) && mounted) {
      setState(() => _mergeFrom = _mergeTo = null);
    }
  }

  Future<void> _hide(String mode) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final String? key = _hideKey;
    if (key == null) return;
    final String name = _nameOf(key);
    final bool remove = mode == 'remove';
    final bool ok = await confirmAction(context,
        title: remove
            ? t.groupPlayerRemoveTitle(name)
            : t.groupPlayerAnonymiseTitle(name),
        body: remove ? t.groupPlayerRemoveBody : t.groupPlayerAnonymiseBody,
        confirmLabel: remove ? t.groupPlayerRemove : t.groupPlayerAnonymise);
    if (ok && mounted) await runOwnerAction((a) => a.hidePlayer(key, mode));
  }

  Widget _picker(String key, AppLocalizations t, String? value,
      ValueChanged<String?> onChanged,
      {String? exclude, String? hint}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: DropdownButton<String>(
        key: ValueKey<String>(key),
        isExpanded: true,
        underline: const SizedBox.shrink(),
        value: value,
        hint: Text(hint ?? t.groupPlayerPick),
        items: <DropdownMenuItem<String>>[
          for (final OwnerJson p in _players)
            if (p['key'] != exclude && p['hidden'] == null)
              DropdownMenuItem<String>(
                value: '${p['key']}',
                child: Text(t.groupPlayerEntry(
                    '${p['name']}', (p['games'] as num?)?.toInt() ?? 0)),
              ),
        ],
        onChanged: onChanged,
      ),
    );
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
        SectionLabel(t.groupMergeSection),
        GroupCard(children: <Widget>[
          _picker('merge-from', t, _mergeFrom,
              (v) => setState(() => _mergeFrom = v),
              exclude: _mergeTo, hint: t.groupMergeFrom),
          _picker('merge-to', t, _mergeTo, (v) => setState(() => _mergeTo = v),
              exclude: _mergeFrom, hint: t.groupMergeInto),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: PillButton(
                label: t.groupMergeButton,
                onPressed:
                    _mergeFrom == null || _mergeTo == null ? null : _merge,
              ),
            ),
          ),
        ]),
        SectionLabel(t.groupPlayerSection),
        GroupCard(children: <Widget>[
          _picker(
              'hide-player', t, _hideKey, (v) => setState(() => _hideKey = v)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: <Widget>[
                PillButton(
                  key: const ValueKey<String>('remove-player'),
                  label: t.groupPlayerRemove,
                  kind: PillKind.danger,
                  onPressed: _hideKey == null ? null : () => _hide('remove'),
                ),
                const SizedBox(width: 10),
                PillButton(
                  key: const ValueKey<String>('anonymise-player'),
                  label: t.groupPlayerAnonymise,
                  onPressed: _hideKey == null ? null : () => _hide('anonymise'),
                ),
              ],
            ),
          ),
        ]),
        SectionLabel(t.groupHiddenSection),
        if (hidden.isEmpty)
          InfoText(t.groupHiddenNone)
        else
          GroupCard(children: <Widget>[
            for (final OwnerJson p in hidden)
              ActionRow(
                key: ValueKey<String>('hidden-${p['key']}'),
                title: '${p['name']}',
                subtitle: p['hidden'] == 'remove'
                    ? t.groupHiddenRemoved
                    : t.groupHiddenAnonymised,
                trailing: PillButton(
                  key: ValueKey<String>('unhide-${p['key']}'),
                  label: t.groupShowAgain,
                  onPressed: () =>
                      runOwnerAction((a) => a.unhidePlayer('${p['key']}')),
                ),
              ),
          ]),
        if (_aliases.isNotEmpty) ...<Widget>[
          SectionLabel(t.groupMergesCurrent),
          GroupCard(children: <Widget>[
            for (final OwnerJson a in _aliases)
              ActionRow(
                title: '${a['from']} → ${_nameOf('${a['to']}')}',
                trailing: PillButton(
                  key: ValueKey<String>('undo-${a['from']}'),
                  label: t.groupMergeUndo,
                  onPressed: () =>
                      runOwnerAction((api) => api.deleteAlias('${a['from']}')),
                ),
              ),
          ]),
        ],
        InfoText(t.groupMergeHiddenNote),
      ],
    );
  }
}
