import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/room.dart';
import '../../providers/app_providers.dart';
import '../../services/group_api.dart';
import '../../services/group_settings.dart';
import '../../services/group_status.dart';
import '../../widgets/group_ui.dart';
import 'owner_common.dart';

/// Games this phone settled that the server says another phone hosts;
/// Rebind makes this phone their host and uploads them again.
class OwnerRebindScreen extends ConsumerStatefulWidget {
  const OwnerRebindScreen({super.key});

  @override
  ConsumerState<OwnerRebindScreen> createState() => _OwnerRebindState();
}

class _OwnerRebindState extends ConsumerState<OwnerRebindScreen>
    with OwnerPage<OwnerRebindScreen> {
  bool _loading = true;
  List<Room> _elsewhere = <Room>[];
  final Set<String> _rebinding = <String>{};

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Future<void> reload() async {
    final List<Room> rooms =
        await ref.read(roomStoreProvider).loadSettledRooms();
    if (!mounted) return;
    final GroupStatus status = GroupStatus.of(ref.read(groupSettingsProvider));
    setState(() {
      _loading = false;
      _elsewhere = rooms
          .where((room) => status.markFor(room) == GameMark.hostedElsewhere)
          .toList();
    });
  }

  Future<void> _rebind(Room room) async {
    if (!_rebinding.add(room.id)) return;
    setState(() {});
    try {
      await _rebindNow(room);
    } finally {
      if (mounted) setState(() => _rebinding.remove(room.id));
    }
  }

  Future<void> _rebindNow(Room room) async {
    final OwnerResult r = await callOwner((a) => a.rebindGame(room.id));
    if (!mounted) return;
    if (!r.ok) return showActionFailed();
    final GroupSettings settings = ref.read(groupSettingsProvider);
    final Map<String, GameState> states = settings.states..remove(room.id);
    await settings.setStates(states);
    ref.read(groupSyncProvider).run();
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    return OwnerPageScaffold(
      title: t.groupGamesElsewhere,
      loading: _loading,
      children: <Widget>[
        SectionLabel(t.groupRebindSection),
        if (_elsewhere.isEmpty)
          InfoText(t.groupRebindNone)
        else
          GroupCard(children: <Widget>[
            for (final Room r in _elsewhere)
              ActionRow(
                title:
                    '${ownerDate((r.settledAt ?? r.createdAt).toLocal())} · #${r.code}',
                subtitle: r.players.map((p) => p.name).join(', '),
                trailing: PillButton(
                  key: ValueKey<String>('rebind-${r.id}'),
                  label: t.groupRebindButton,
                  onPressed:
                      _rebinding.contains(r.id) ? null : () => _rebind(r),
                ),
              ),
          ]),
      ],
    );
  }
}
