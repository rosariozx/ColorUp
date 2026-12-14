import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/group_api.dart';
import '../services/group_link.dart';
import '../services/group_settings.dart';
import '../services/group_status.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/group_ui.dart';
import 'owner/owner_common.dart';
import 'owner/owner_games_screen.dart';
import 'owner/owner_players_screen.dart';
import 'owner/owner_rebind_screen.dart';
import 'owner/owner_seasons_screen.dart';

/// Owner-only maintenance of the joined group: a short menu (public switch,
/// Manage rows with counts, reset join link). The pages behind the rows do
/// the work; counts reload when a page is closed.
class GroupOwnerToolsScreen extends ConsumerStatefulWidget {
  const GroupOwnerToolsScreen({super.key});

  @override
  ConsumerState<GroupOwnerToolsScreen> createState() => _OwnerToolsState();
}

class _OwnerToolsState extends ConsumerState<GroupOwnerToolsScreen>
    with OwnerPage<GroupOwnerToolsScreen> {
  bool _loading = true;
  bool _loadFailed = false;

  bool _public = true;

  /// False while the public flag couldn't be loaded: the switch is off-limits.
  bool _statsOk = false;
  int? _seasons, _players, _games;

  /// The season the Games count is for (the current one).
  String? _seasonName;
  int _elsewhere = 0;
  String? _newJoin;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Future<void> reload() async {
    final List<OwnerResult> r = await Future.wait(<Future<OwnerResult>>[
      callOwner((a) => a.statsFor()),
      callOwner((a) => a.players()),
    ]);
    final List<Room> rooms =
        await ref.read(roomStoreProvider).loadSettledRooms();
    if (!mounted) return;
    final GroupStatus status = GroupStatus.of(ref.read(groupSettingsProvider));
    setState(() {
      _loading = false;
      _loadFailed = r.any((x) => !x.ok);
      _statsOk = r[0].ok;
      if (r[0].ok) {
        final OwnerJson s = r[0].map;
        final Object? g = s['group'];
        _public = g is Map ? g['public'] != false : true;
        _seasons = manualSeasons(ownerList(s['seasons'])).length;
        _games = ownerList(s['games']).length;
        final Object? sea = s['season'];
        final Object? name = sea is Map ? sea['name'] : null;
        _seasonName = name is String && name.isNotEmpty ? name : null;
      }
      if (r[1].ok) {
        _players = r[1].list.where((p) => p['hidden'] == null).length;
      }
      _elsewhere = rooms
          .where((room) => status.markFor(room) == GameMark.hostedElsewhere)
          .length;
    });
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await reload();
  }

  Future<void> _setPublic(bool v) async {
    setState(() => _public = v);
    final bool ok = await runOwnerAction((a) => a.setPublic(v));
    if (!ok && mounted) setState(() => _public = !v);
  }

  Future<void> _resetKey() async {
    final AppLocalizations t = AppLocalizations.of(context);
    final bool ok = await confirmAction(context,
        title: t.groupResetJoinLinkTitle,
        body: t.groupResetKeyBody,
        confirmLabel: t.groupResetJoinLinkButton);
    if (!ok || !mounted) return;
    final OwnerResult r = await callOwner((a) => a.resetGroupKey());
    if (!mounted) return;
    final Object? join = r.map['join'];
    if (!r.ok || join is! String) return showActionFailed();
    // The owner's own stored link is the owner link and keeps working.
    setState(() => _newJoin = join);
  }

  bool _sharing = false;

  /// Shares the group's current join link, fetched from the server. When the
  /// server doesn't have it yet (older groups), asks for it once.
  Future<void> _shareJoin() async {
    final GroupApi? api = ownerApi;
    if (_sharing || api == null) return;
    setState(() => _sharing = true);
    try {
      final JoinLinkResult r = await api.joinLink();
      if (!mounted) return;
      String? url = r.url;
      if (r.status == JoinLinkStatus.notStored) url = await _askJoinLink(api);
      if (!mounted) return;
      if (r.status == JoinLinkStatus.failed) return showActionFailed();
      if (url == null) return;
      final AppLocalizations t = AppLocalizations.of(context);
      final String name = ref.read(groupSettingsProvider).groupName ?? '';
      await ref.read(textSharerProvider)(
          t.groupJoinShareText(name, url), _origin());
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  /// "Paste the current join link": saved on the server (checked against the
  /// group's key; nothing is reset). Returns the link, or null if cancelled.
  Future<String?> _askJoinLink(GroupApi api) => showDialog<String>(
      context: context, builder: (_) => _PasteJoinDialog(api: api));

  /// Shares this phone's owner link after a warning: it gives full control.
  Future<void> _shareOwner() async {
    final AppLocalizations t = AppLocalizations.of(context);
    final GroupSettings settings = ref.read(groupSettingsProvider);
    final GroupLink? link = settings.link;
    if (link == null || !link.isOwner) return showActionFailed();
    final bool ok = await confirmAction(context,
        title: t.groupShareOwnerTitle,
        body: t.groupShareOwnerBody,
        confirmLabel: t.groupShare);
    if (!ok || !mounted) return;
    await ref.read(textSharerProvider)(
        t.groupOwnerShareText(settings.groupName ?? '', link.url), _origin());
  }

  Rect? _origin() {
    final RenderObject? box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final String? newJoin = _newJoin;
    return OwnerPageScaffold(
      title: t.groupOwnerToolsTitle,
      loading: _loading,
      children: <Widget>[
        if (_loadFailed) ...<Widget>[
          const SizedBox(height: 12),
          OwnerLoadFailedBanner(onRetry: reload),
        ],
        SectionLabel(t.groupScoreboardLabel),
        GroupCard(children: <Widget>[
          ActionRow(
            title: t.groupPublicPage,
            subtitle: t.groupPublicPageHint,
            trailing: Switch(
              key: const ValueKey<String>('public-switch'),
              value: _public,
              onChanged: _statsOk ? _setPublic : null,
            ),
          ),
        ]),
        SectionLabel(t.groupManageLabel),
        GroupCard(children: <Widget>[
          NavRow(
            title: t.groupSeasons,
            trailingText: _seasons?.toString(),
            onTap: () => _open(const OwnerSeasonsScreen()),
          ),
          NavRow(
            title: t.groupPlayers,
            trailingText: _players?.toString(),
            onTap: () => _open(const OwnerPlayersScreen()),
          ),
          NavRow(
            title: t.groupGames,
            subtitle: _seasonName == null
                ? null
                : t.groupGamesSeasonCount(_seasonName!),
            trailingText: _games?.toString(),
            onTap: () => _open(const OwnerGamesScreen()),
          ),
          NavRow(
            title: t.groupGamesElsewhere,
            trailingText: '$_elsewhere',
            onTap: () => _open(const OwnerRebindScreen()),
          ),
        ]),
        SectionLabel(t.groupInviteLinks),
        GroupCard(children: <Widget>[
          ActionRow(
            title: t.groupJoinLinkLabel,
            subtitle: t.groupJoinLinkRowHint,
            trailing: PillButton(
              key: const ValueKey<String>('share-join'),
              label: t.groupShare,
              onPressed: _sharing ? null : _shareJoin,
            ),
          ),
          ActionRow(
            title: t.groupOwnerLinkRow,
            subtitle: t.groupOwnerLinkRowHint,
            trailing: PillButton(
              key: const ValueKey<String>('share-owner'),
              label: t.groupShare,
              onPressed: _shareOwner,
            ),
          ),
          ActionRow(
            title: t.groupResetJoinLink,
            subtitle: t.groupResetJoinLinkHint,
            trailing: PillButton(
              label: t.groupResetPill,
              kind: PillKind.danger,
              onPressed: _resetKey,
            ),
          ),
        ]),
        if (newJoin != null) ...<Widget>[
          SectionLabel(t.groupNewJoinLink),
          GroupCard(children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(16),
              child: SelectableText(newJoin,
                  key: const ValueKey<String>('new-join-link')),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: <Widget>[
                  PillButton(
                    label: t.groupCopy,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: newJoin));
                      if (mounted) showToast(t.groupCopied);
                    },
                  ),
                  const SizedBox(width: 10),
                  PillButton(
                    label: t.groupShare,
                    onPressed: () =>
                        ref.read(textSharerProvider)(newJoin, _origin()),
                  ),
                ],
              ),
            ),
          ]),
          InfoText(t.groupNewJoinNote),
        ],
      ],
    );
  }
}

class _PasteJoinDialog extends StatefulWidget {
  final GroupApi api;
  const _PasteJoinDialog({required this.api});

  @override
  State<_PasteJoinDialog> createState() => _PasteJoinDialogState();
}

class _PasteJoinDialogState extends State<_PasteJoinDialog> {
  final TextEditingController _field = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final AppLocalizations t = AppLocalizations.of(context);
    setState(() => _busy = true);
    OwnerResult r;
    try {
      r = await widget.api.saveJoinLink(_field.text);
    } catch (_) {
      r = const OwnerResult(OwnerStatus.offline);
    }
    if (!mounted) return;
    final Object? j = r.map['join'];
    if (r.ok && j is String) return Navigator.pop(context, j);
    setState(() {
      _busy = false;
      _error = r.status == OwnerStatus.invalid
          ? t.groupSaveJoinWrong
          : t.groupActionFailed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.groupSaveJoinTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(t.groupSaveJoinBody),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey<String>('paste-join'),
              controller: _field,
              autocorrect: false,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                hintText: 'https://…/j/…',
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.buttonCancel),
        ),
        TextButton(
          onPressed: _busy ? null : _save,
          child: Text(t.groupSaveJoinButton),
        ),
      ],
    );
  }
}
