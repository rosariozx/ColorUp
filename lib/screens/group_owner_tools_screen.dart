import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/group_api.dart';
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
        SectionLabel(t.groupJoinLinkLabel),
        GroupCard(children: <Widget>[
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
