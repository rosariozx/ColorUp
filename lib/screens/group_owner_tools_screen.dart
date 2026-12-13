import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/group_api.dart';
import '../services/group_settings.dart';
import '../services/group_status.dart';
import '../theme/app_palette.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/primary_button.dart';
import '../widgets/secondary_button.dart';

typedef _Json = Map<String, Object?>;

/// Owner-only maintenance of the joined group. The owner key is never shown,
/// copied or shared from here.
class GroupOwnerToolsScreen extends ConsumerStatefulWidget {
  const GroupOwnerToolsScreen({super.key});

  @override
  ConsumerState<GroupOwnerToolsScreen> createState() => _OwnerToolsState();
}

class _OwnerToolsState extends ConsumerState<GroupOwnerToolsScreen> {
  GroupApi? _api;
  bool _loading = true;
  bool _failed = false;
  bool _loadFailed = false;

  bool _public = true;
  String? _season;
  List<_Json> _seasons = <_Json>[];
  List<_Json> _games = <_Json>[];
  List<_Json> _players = <_Json>[];
  List<_Json> _aliases = <_Json>[];
  List<_Json> _removed = <_Json>[];
  List<Room> _elsewhere = <Room>[];

  final TextEditingController _seasonName = TextEditingController();
  DateTime _seasonDate = DateTime.now();
  String? _mergeFrom, _mergeTo, _hideKey;
  String? _newJoin;

  @override
  void initState() {
    super.initState();
    _api = GroupApi.forSettings(
        ref.read(httpClientProvider), ref.read(groupSettingsProvider));
    _load();
  }

  @override
  void dispose() {
    _seasonName.dispose();
    super.dispose();
  }

  Future<void> _load({String? season}) async {
    final GroupApi? api = _api;
    if (api == null) return;
    final List<OwnerResult> r = await Future.wait(<Future<OwnerResult>>[
      api.statsFor(season: season ?? _season),
      api.players(),
      api.aliases(),
      api.removedGames(),
    ]);
    final List<Room> rooms =
        await ref.read(roomStoreProvider).loadSettledRooms();
    if (!mounted) return;
    final GroupStatus status = GroupStatus.of(ref.read(groupSettingsProvider));
    setState(() {
      _loading = false;
      _loadFailed = r.any((x) => !x.ok);
      _failed = !r[0].ok;
      if (r[0].ok) {
        final _Json s = r[0].map;
        final Object? g = s['group'];
        _public = g is Map ? g['public'] != false : true;
        final Object? sea = s['season'];
        _season = sea is Map ? sea['id'] as String? : _season;
        _seasons = _list(s['seasons']);
        _games = _list(s['games']);
      }
      if (r[1].ok) _players = r[1].list;
      if (r[2].ok) _aliases = r[2].list;
      if (r[3].ok) _removed = r[3].list;
      if (_mergeFrom != null && !_selectable(_mergeFrom!)) {
        _mergeFrom = null;
      }
      if (_mergeTo != null && !_selectable(_mergeTo!)) {
        _mergeTo = null;
      }
      if (_hideKey != null && !_selectable(_hideKey!)) {
        _hideKey = null;
      }
      _elsewhere = rooms
          .where((room) => status.markFor(room) == GameMark.hostedElsewhere)
          .toList();
    });
  }

  List<_Json> _list(Object? v) => v is List
      ? <_Json>[
          for (final Object? e in v)
            if (e is Map) e.cast<String, Object?>(),
        ]
      : <_Json>[];

  void _toast(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  /// Runs [call]; reloads on success, toasts on failure. True on success.
  Future<bool> _do(Future<OwnerResult> Function(GroupApi api) call) async {
    final GroupApi? api = _api;
    if (api == null) return false;
    OwnerResult r;
    try {
      r = await call(api);
    } catch (_) {
      r = const OwnerResult(OwnerStatus.offline);
    }
    if (!mounted) return false;
    if (!r.ok) {
      _toast(AppLocalizations.of(context).groupActionFailed);
      return false;
    }
    await _load();
    return true;
  }

  /// A picker selection survives a reload only while it is still offered.
  bool _selectable(String key) =>
      _players.any((p) => p['key'] == key && p['hidden'] == null);

  String _nameOf(String key) {
    for (final _Json p in _players) {
      if (p['key'] == key) return '${p['name']}';
    }
    return key;
  }

  String _names(Object? players) => players is List
      ? players
          .map((p) => p is Map ? '${p['name']}' : '$p')
          .join(', ')
      : '';

  String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // ---- actions --------------------------------------------------------

  Future<void> _setPublic(bool v) async {
    setState(() => _public = v);
    final bool ok = await _do((a) => a.setPublic(v));
    if (!ok && mounted) setState(() => _public = !v);
  }

  Future<void> _previewSeason() async {
    final AppLocalizations t = AppLocalizations.of(context);
    final GroupApi? api = _api;
    final String name = _seasonName.text.trim();
    if (api == null || name.isEmpty) return;
    final String date = _date(_seasonDate);
    final OwnerResult r = await api.previewSeason(name, date);
    if (!mounted) return;
    if (!r.ok) return _toast(t.groupActionFailed);
    final List<_Json> moves = _list(r.map['moves']);
    final bool go = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(t.groupSeasonPreviewTitle),
            content: SizedBox(
              width: double.maxFinite,
              child: moves.isEmpty
                  ? Text(t.groupSeasonNoMoves)
                  : ListView(
                      shrinkWrap: true,
                      children: <Widget>[
                        for (final _Json m in moves)
                          ListTile(
                            dense: true,
                            title: Text('${m['date']}'),
                            subtitle: Text(_names(m['players'])),
                          ),
                      ],
                    ),
            ),
            actions: <Widget>[
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(t.groupCancel)),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(t.groupSeasonStart)),
            ],
          ),
        ) ??
        false;
    if (!go || !mounted) return;
    if (await _do((a) => a.addSeason(name, date))) _seasonName.clear();
  }

  Future<void> _deleteSeason(_Json s) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final bool ok = await confirmAction(context,
        title: t.groupSeasonDeleteTitle('${s['name']}'),
        body: t.groupSeasonDeleteBody,
        confirmLabel: t.groupSeasonDelete);
    if (ok && mounted) {
      if (await _do((a) => a.deleteSeason('${s['id']}')) && mounted) {
        // The deleted season may have been the one on screen.
        if (_season == '${s['id']}') {
          _season = null;
          await _load();
        }
      }
    }
  }

  Future<void> _removeGame(_Json g) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final bool ok = await confirmAction(context,
        title: t.groupRemoveGameTitle,
        body: t.groupRemoveGameBody,
        confirmLabel: t.groupRemoveConfirm);
    if (ok && mounted) await _do((a) => a.deleteGame('${g['id']}'));
  }

  Future<void> _hide(String mode) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final String? key = _hideKey;
    if (key == null) return;
    final String name =
        '${_players.firstWhere((p) => p['key'] == key)['name']}';
    final bool remove = mode == 'remove';
    final bool ok = await confirmAction(context,
        title: remove
            ? t.groupPlayerRemoveTitle(name)
            : t.groupPlayerAnonymiseTitle(name),
        body: remove ? t.groupPlayerRemoveBody : t.groupPlayerAnonymiseBody,
        confirmLabel:
            remove ? t.groupPlayerRemove : t.groupPlayerAnonymise);
    if (ok && mounted) await _do((a) => a.hidePlayer(key, mode));
  }

  Future<void> _rebind(Room room) async {
    final GroupApi? api = _api;
    if (api == null) return;
    final OwnerResult r = await api.rebindGame(room.id);
    if (!mounted) return;
    if (!r.ok) return _toast(AppLocalizations.of(context).groupActionFailed);
    final GroupSettings settings = ref.read(groupSettingsProvider);
    final Map<String, GameState> states = settings.states..remove(room.id);
    await settings.setStates(states);
    ref.read(groupSyncProvider).run();
    await _load();
  }

  Future<void> _resetKey() async {
    final AppLocalizations t = AppLocalizations.of(context);
    final GroupApi? api = _api;
    if (api == null) return;
    final bool ok = await confirmAction(context,
        title: t.groupResetKeyTitle,
        body: t.groupResetKeyBody,
        confirmLabel: t.groupResetKeyButton);
    if (!ok || !mounted) return;
    final OwnerResult r = await api.resetGroupKey();
    if (!mounted) return;
    final Object? join = r.map['join'];
    if (!r.ok || join is! String) return _toast(t.groupActionFailed);
    // The owner's own stored link is the owner link and keeps working.
    setState(() => _newJoin = join);
  }

  Rect? _origin() {
    final RenderObject? box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  // ---- build ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    return Scaffold(
      appBar: AppBar(title: Text(t.groupOwnerToolsTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(18),
                children: <Widget>[
                  if (_failed || _loadFailed) ...<Widget>[
                    Text(t.groupLoadFailed,
                        style: TextStyle(color: palette.loss)),
                    TextButton(
                        key: const ValueKey<String>('retry-load'),
                        onPressed: () => _load(),
                        child: Text(t.groupRetry)),
                  ],
                  SwitchListTile(
                    key: const ValueKey<String>('public-switch'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(t.groupPublicSwitch),
                    subtitle: Text(t.groupPublicHint),
                    value: _public,
                    onChanged: _setPublic,
                  ),
                  _section(t.groupSeasonSection, _seasonSection(t)),
                  _section(t.groupMergeSection, _mergeSection(t, palette)),
                  _section(t.groupPlayerSection, _hideSection(t)),
                  _section(t.groupHiddenSection, _hiddenSection(t, palette)),
                  _section(t.groupRemoveGameSection, _removeGameSection(t, palette)),
                  _section(t.groupRemovedGamesSection, _removedSection(t, palette)),
                  _section(t.groupRebindSection, _rebindSection(t, palette)),
                  _section(t.groupResetKeySection, _resetSection(t, palette)),
                ],
              ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      );

  List<Widget> _seasonSection(AppLocalizations t) {
    final List<_Json> manual = _seasons
        .where((s) => '${s['id']}'.startsWith('m'))
        .toList();
    return <Widget>[
      TextField(
        key: const ValueKey<String>('season-name'),
        controller: _seasonName,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(hintText: t.groupSeasonName),
      ),
      TextButton(
        onPressed: () async {
          final DateTime? d = await showDatePicker(
              context: context,
              initialDate: _seasonDate,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100));
          if (d != null) setState(() => _seasonDate = d);
        },
        child: Text(t.groupSeasonStarts(_date(_seasonDate))),
      ),
      SecondaryButton(
          label: t.groupSeasonPreview,
          onPressed: _seasonName.text.trim().isEmpty ? null : _previewSeason),
      for (final _Json s in manual)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${s['name']}'),
          trailing: IconButton(
            key: ValueKey<String>('del-season-${s['id']}'),
            tooltip: t.groupSeasonDelete,
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _deleteSeason(s),
          ),
        ),
    ];
  }

  Widget _playerDropdown(String key, AppLocalizations t, String? value,
      ValueChanged<String?> onChanged,
      {String? exclude}) {
    return DropdownButton<String>(
      key: ValueKey<String>(key),
      isExpanded: true,
      value: value,
      hint: Text(t.groupPlayerPick),
      items: <DropdownMenuItem<String>>[
        for (final _Json p in _players)
          if (p['key'] != exclude && p['hidden'] == null)
            DropdownMenuItem<String>(
              value: '${p['key']}',
              child: Text(t.groupPlayerEntry(
                  '${p['name']}', (p['games'] as num?)?.toInt() ?? 0)),
            ),
      ],
      onChanged: onChanged,
    );
  }

  List<Widget> _mergeSection(AppLocalizations t, AppPalette palette) {
    return <Widget>[
      Text(t.groupMergeFrom, style: TextStyle(color: palette.muted)),
      _playerDropdown('merge-from', t, _mergeFrom,
          (v) => setState(() => _mergeFrom = v),
          exclude: _mergeTo),
      Text(t.groupMergeInto, style: TextStyle(color: palette.muted)),
      _playerDropdown(
          'merge-to', t, _mergeTo, (v) => setState(() => _mergeTo = v),
          exclude: _mergeFrom),
      const SizedBox(height: 8),
      PrimaryButton(
        label: t.groupMergeButton,
        onPressed: _mergeFrom == null || _mergeTo == null
            ? null
            : () async {
                final String from = _mergeFrom!, to = _mergeTo!;
                if (await _do((a) => a.addAlias(from, to)) && mounted) {
                  setState(() => _mergeFrom = _mergeTo = null);
                }
              },
      ),
      if (_aliases.isNotEmpty) ...<Widget>[
        const SizedBox(height: 12),
        Text(t.groupMergesCurrent, style: TextStyle(color: palette.muted)),
        for (final _Json a in _aliases)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${a['from']} → ${_nameOf('${a['to']}')}'),
            trailing: TextButton(
              key: ValueKey<String>('undo-${a['from']}'),
              onPressed: () => _do((api) => api.deleteAlias('${a['from']}')),
              child: Text(t.groupMergeUndo),
            ),
          ),
      ],
      const SizedBox(height: 6),
      Text(t.groupMergeHiddenNote,
          style: TextStyle(color: palette.muted, fontSize: 12)),
    ];
  }

  List<Widget> _hideSection(AppLocalizations t) => <Widget>[
        _playerDropdown(
            'hide-player', t, _hideKey, (v) => setState(() => _hideKey = v)),
        Row(
          children: <Widget>[
            Expanded(
              child: SecondaryButton(
                label: t.groupPlayerRemove,
                onPressed: _hideKey == null ? null : () => _hide('remove'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SecondaryButton(
                label: t.groupPlayerAnonymise,
                onPressed: _hideKey == null ? null : () => _hide('anonymise'),
              ),
            ),
          ],
        ),
      ];

  List<Widget> _hiddenSection(AppLocalizations t, AppPalette palette) {
    final List<_Json> hidden =
        _players.where((p) => p['hidden'] != null).toList();
    return <Widget>[
      if (hidden.isEmpty)
        Text(t.groupHiddenNone, style: TextStyle(color: palette.muted)),
      for (final _Json p in hidden)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${p['name']}'),
          subtitle: Text(p['hidden'] == 'remove'
              ? t.groupHiddenRemoved
              : t.groupHiddenAnonymised),
          trailing: TextButton(
            key: ValueKey<String>('unhide-${p['key']}'),
            onPressed: () => _do((a) => a.unhidePlayer('${p['key']}')),
            child: Text(t.groupShowAgain),
          ),
        ),
    ];
  }

  List<Widget> _removeGameSection(AppLocalizations t, AppPalette palette) =>
      <Widget>[
        if (_seasons.isNotEmpty)
          DropdownButton<String>(
            key: const ValueKey<String>('game-season'),
            isExpanded: true,
            value: _seasons.any((s) => s['id'] == _season) ? _season : null,
            items: <DropdownMenuItem<String>>[
              for (final _Json s in _seasons)
                DropdownMenuItem<String>(
                    value: '${s['id']}', child: Text('${s['name']}')),
            ],
            onChanged: (v) => _load(season: v),
          ),
        if (_games.isEmpty)
          Text(t.groupRemoveGameNone, style: TextStyle(color: palette.muted)),
        for (final _Json g in _games)
          ListTile(
            key: ValueKey<String>('game-${g['id']}'),
            contentPadding: EdgeInsets.zero,
            title: Text('${g['date']}'),
            subtitle: Text(_names(g['players'])),
            trailing: IconButton(
              tooltip: t.groupRemoveConfirm,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _removeGame(g),
            ),
          ),
      ];

  List<Widget> _removedSection(AppLocalizations t, AppPalette palette) =>
      <Widget>[
        if (_removed.isEmpty)
          Text(t.groupRemovedNone, style: TextStyle(color: palette.muted))
        else
          Text(t.groupRestoreNote,
              style: TextStyle(color: palette.muted, fontSize: 13)),
        for (final _Json g in _removed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${g['date']}'),
            subtitle: Text(_names(g['players'])),
            trailing: TextButton(
              key: ValueKey<String>('restore-${g['id']}'),
              onPressed: () => _do((a) => a.restoreGame('${g['id']}')),
              child: Text(t.groupRestore),
            ),
          ),
      ];

  List<Widget> _rebindSection(AppLocalizations t, AppPalette palette) =>
      <Widget>[
        if (_elsewhere.isEmpty)
          Text(t.groupRebindNone, style: TextStyle(color: palette.muted)),
        for (final Room r in _elsewhere)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${_date((r.settledAt ?? r.createdAt).toLocal())} · #${r.code}'),
            subtitle: Text(r.players.map((p) => p.name).join(', '),
                maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: TextButton(
              key: ValueKey<String>('rebind-${r.id}'),
              onPressed: () => _rebind(r),
              child: Text(t.groupRebindButton),
            ),
          ),
      ];

  List<Widget> _resetSection(AppLocalizations t, AppPalette palette) =>
      <Widget>[
        SecondaryButton(label: t.groupResetKeyButton, onPressed: _resetKey),
        if (_newJoin != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(t.groupNewJoinLink, style: TextStyle(color: palette.muted)),
          SelectableText(_newJoin!,
              key: const ValueKey<String>('new-join-link')),
          const SizedBox(height: 6),
          Text(t.groupNewJoinNote,
              style: TextStyle(color: palette.muted, fontSize: 12)),
          Row(
            children: <Widget>[
              TextButton(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _newJoin!));
                  if (mounted) _toast(t.groupCopied);
                },
                child: Text(t.groupCopy),
              ),
              TextButton(
                onPressed: () =>
                    ref.read(textSharerProvider)(_newJoin!, _origin()),
                child: Text(t.groupShare),
              ),
            ],
          ),
        ],
      ];
}
