import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import '../widgets/history_row.dart';
import '../widgets/language_picker_button.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  List<Room> _rooms = <Room>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await ref.read(roomStoreProvider).loadSettledRooms();
    if (!mounted) return;
    setState(() {
      _rooms = list;
      _loading = false;
    });
  }

  Future<void> _delete(Room room, int index) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final store = ref.read(roomStoreProvider);
    setState(() => _rooms.removeAt(index));
    await store.deleteRoom(room.code);
    messenger.showSnackBar(
      SnackBar(
        content: Text(t.historyDeleted),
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
        actions: const <Widget>[LanguagePickerButton()],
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
                      key: ValueKey<String>(r.code),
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
                        onTap: () async {
                          await context.push('/result/${r.code}');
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
