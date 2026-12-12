import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/group_status.dart';
import '../theme/app_palette.dart';
import '../widgets/history_row.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  List<Room> _rooms = <Room>[];
  bool _loading = true;
  GroupStatus? _status;
  StreamSubscription<void>? _syncSub;

  @override
  void initState() {
    super.initState();
    _syncSub = ref.read(groupSyncProvider).onRunComplete.listen((_) {
      if (!mounted || _loading) return;
      setState(() => _status = GroupStatus.of(ref.read(groupSettingsProvider)));
    });
    _load();
  }

  @override
  void dispose() {
    _syncSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await ref.read(roomStoreProvider).loadSettledRooms();
    if (!mounted) return;
    setState(() {
      _status = GroupStatus.of(ref.read(groupSettingsProvider));
      _rooms = list;
      _loading = false;
    });
  }

  Future<void> _delete(Room room, int index) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final store = ref.read(roomStoreProvider);
    final GroupStatus? status = _status;
    final bool staysOnBoard =
        status != null && status.isJoined && status.isUploaded(room);
    final String deletedText = staysOnBoard
        ? t.historyDeletedStays(status.groupName ?? t.groupFallbackName)
        : t.historyDeleted;
    setState(() => _rooms.removeAt(index));
    await store.deleteRoom(room.id);
    messenger.showSnackBar(
      SnackBar(
        content: Text(deletedText),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: t.historyUndo,
          onPressed: () async {
            await store.saveRoom(room);
            if (!mounted) return;
            setState(() => _rooms.insert(index, room));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.historyTitle),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rooms.isEmpty
              ? SafeArea(
                  child: Center(
                    // Bottom padding equal to the AppBar height pulls the
                    // centered block up by half that amount, so it reads as
                    // centered on the full screen rather than only within the
                    // region below the app bar.
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: kToolbarHeight),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            width: 72,
                            height: 72,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: palette.surfaceAlt,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.history,
                                size: 32, color: palette.muted),
                          ),
                          const SizedBox(height: 12),
                          Text(t.historyEmptyTitle,
                              style: theme.textTheme.titleMedium),
                          const SizedBox(height: 6),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 32),
                            child: Text(
                              t.historyEmptyBody,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: palette.muted, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: _rooms.length,
                  separatorBuilder: (_, __) => Padding(
                    padding: const EdgeInsets.only(left: 84),
                    child: Divider(height: 1, color: palette.border),
                  ),
                  itemBuilder: (ctx, i) {
                    final r = _rooms[i];
                    return Dismissible(
                      key: ValueKey<String>(r.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: palette.loss,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24),
                        child: const Icon(Icons.delete_outline,
                            color: Colors.white, size: 22),
                      ),
                      onDismissed: (_) => _delete(r, i),
                      child: HistoryRow(
                        room: r,
                        mark: _status?.markFor(r) ?? GameMark.none,
                        onTap: () async {
                          await context.push('/result/${r.id}');
                          // The game may have been edited there.
                          if (mounted) _load();
                        },
                      ),
                    );
                  },
                ),
    );
  }
}
