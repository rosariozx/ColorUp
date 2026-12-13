import 'dart:async';

import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/group_api.dart';
import '../services/group_link.dart';
import '../services/group_settings.dart';
import '../services/group_status.dart';
import '../theme/app_palette.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/primary_button.dart';
import '../widgets/secondary_button.dart';
import 'group_owner_tools_screen.dart';

/// The joined-group body of `/group`: status, scoreboard links, owner tools
/// and Leave. [onLeft] runs after the phone has left the group.
class GroupScreen extends ConsumerStatefulWidget {
  final VoidCallback onLeft;
  const GroupScreen({super.key, required this.onLeft});

  @override
  ConsumerState<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends ConsumerState<GroupScreen> {
  StreamSubscription<void>? _sub;
  int _pending = 0;
  int _hosted = 0;
  int _invalid = 0;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _sub = ref.read(groupSyncProvider).onRunComplete.listen((_) => _load());
    _load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final List<Room> rooms =
        await ref.read(roomStoreProvider).loadSettledRooms();
    if (!mounted) return;
    final GroupStatus status = GroupStatus.of(ref.read(groupSettingsProvider));
    int pending = 0, hosted = 0, invalid = 0;
    for (final Room r in rooms) {
      switch (status.markFor(r)) {
        case GameMark.pending:
          pending++;
        case GameMark.hostedElsewhere:
          hosted++;
        case GameMark.invalid:
          invalid++;
        case GameMark.none:
          break;
      }
    }
    setState(() {
      _pending = pending;
      _hosted = hosted;
      _invalid = invalid;
      _loaded = true;
    });
  }

  Future<void> _refresh() async {
    await ref.read(groupSyncProvider).run();
    await _load();
  }

  String _publicUrl(GroupLink link) {
    final String lang =
        Localizations.localeOf(context).languageCode == 'zh' ? 'zh' : 'en';
    return '${link.base}/s/${link.slug}?lang=$lang';
  }

  Rect? _origin() {
    final RenderObject? box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _toast(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _allTime() async {
    final AppLocalizations t = AppLocalizations.of(context);
    final GroupApi? api = GroupApi.forSettings(
        ref.read(httpClientProvider), ref.read(groupSettingsProvider));
    if (api == null) return;
    final OwnerResult r = await api.ownerView();
    if (!mounted) return;
    final Object? url = r.map['url'];
    if (!r.ok || url is! String) return _toast(t.groupActionFailed);
    await _open(Uri.parse(url));
  }

  Future<void> _open(Uri uri) async {
    bool ok = false;
    try {
      ok = await ref.read(urlLauncherProvider)(uri);
    } catch (_) {}
    if (!ok && mounted) _toast(AppLocalizations.of(context).groupActionFailed);
  }

  Future<void> _leave() async {
    final AppLocalizations t = AppLocalizations.of(context);
    final bool ok = await confirmAction(context,
        title: t.groupLeaveConfirmTitle,
        body: t.groupLeaveConfirmBody,
        confirmLabel: t.groupLeave);
    if (!ok || !mounted) return;
    await ref.read(groupSettingsProvider).leave();
    if (mounted) widget.onLeft();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final GroupSettings settings = ref.read(groupSettingsProvider);
    final GroupLink? link = settings.link;
    if (link == null) return const SizedBox.shrink();

    final List<String> lines = <String>[];
    bool bad = false;
    if (settings.rejected) {
      lines.add(t.groupStatusRejected);
      bad = true;
    } else if (_loaded) {
      if (_pending > 0) lines.add(t.groupStatusWaiting(_pending));
      if (_hosted > 0) lines.add(t.groupStatusHostedElsewhere(_hosted));
      if (_invalid > 0) lines.add(t.groupStatusInvalid(_invalid));
      if (lines.isEmpty) lines.add(t.groupStatusAllSent);
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(18),
        children: <Widget>[
          Text(settings.groupName ?? t.groupFallbackName,
              style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          for (final String l in lines)
            Text(l,
                style: TextStyle(
                    color: bad ? palette.loss : palette.muted, fontSize: 13)),
          const SizedBox(height: 18),
          PrimaryButton(
            label: t.groupViewScoreboard,
            onPressed: () => _open(Uri.parse(_publicUrl(link))),
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            label: t.groupShareScoreboard,
            onPressed: () => ref
                .read(textSharerProvider)(_publicUrl(link), _origin()),
          ),
          if (link.isOwner) ...<Widget>[
            const SizedBox(height: 10),
            SecondaryButton(label: t.groupAllTime, onPressed: _allTime),
            const SizedBox(height: 10),
            SecondaryButton(
              label: t.groupOwnerTools,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const GroupOwnerToolsScreen())),
            ),
          ],
          const SizedBox(height: 24),
          SecondaryButton(label: t.groupLeave, onPressed: _leave),
        ],
      ),
    );
  }
}
