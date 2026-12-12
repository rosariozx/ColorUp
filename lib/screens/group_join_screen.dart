import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/group_settings.dart';
import '../services/group_status.dart';
import '../services/group_sync.dart';
import '../theme/app_palette.dart';
import '../widgets/primary_button.dart';
import '../widgets/secondary_button.dart';

/// `/group`: join a group by invite link, then pick which past games to add.
/// When already joined it shows a minimal placeholder (replaced by the full
/// Group screen later).
class GroupJoinScreen extends ConsumerStatefulWidget {
  const GroupJoinScreen({super.key});

  @override
  ConsumerState<GroupJoinScreen> createState() => _GroupJoinScreenState();
}

class _GroupJoinScreenState extends ConsumerState<GroupJoinScreen> {
  final TextEditingController _link = TextEditingController();
  bool _picking = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final AppLocalizations t = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final JoinOutcome outcome =
        await ref.read(groupSyncProvider).joinFromLink(_link.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (outcome) {
        case JoinOutcome.joined:
          _picking = true;
        case JoinOutcome.invalidLink:
          _error = t.groupErrorInvalidLink;
        case JoinOutcome.rejected:
          _error = t.groupErrorRejected;
        case JoinOutcome.offline:
          _error = t.groupErrorOffline;
      }
    });
  }

  Future<void> _leave() async {
    await ref.read(groupSettingsProvider).leave();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final GroupSettings settings = ref.read(groupSettingsProvider);
    final bool joined = settings.isJoined;
    final Widget body;
    if (joined && _picking) {
      body = _HistoryPicker(onDone: () => setState(() => _picking = false));
    } else if (joined) {
      body = _JoinedPlaceholder(
        name: settings.groupName ?? t.groupFallbackName,
        onLeave: _leave,
      );
    } else {
      body = _JoinForm(
        controller: _link,
        error: _error,
        busy: _busy,
        onJoin: _join,
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(t.groupScreenTitle)),
      body: SafeArea(child: body),
    );
  }
}

class _JoinForm extends StatelessWidget {
  final TextEditingController controller;
  final String? error;
  final bool busy;
  final VoidCallback onJoin;
  const _JoinForm({
    required this.controller,
    required this.error,
    required this.busy,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: <Widget>[
        Text(t.groupJoinTitle, style: theme.textTheme.titleLarge),
        const SizedBox(height: 14),
        TextField(
          controller: controller,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(hintText: t.groupJoinHint),
        ),
        if (error != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(error!, style: TextStyle(color: palette.loss, fontSize: 13)),
        ],
        const SizedBox(height: 16),
        PrimaryButton(
          label: t.groupJoinButton,
          onPressed: busy ? null : onJoin,
        ),
      ],
    );
  }
}

class _JoinedPlaceholder extends StatelessWidget {
  final String name;
  final VoidCallback onLeave;
  const _JoinedPlaceholder({required this.name, required this.onLeave});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.all(18),
      children: <Widget>[
        Text(name, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 20),
        SecondaryButton(label: t.groupLeave, onPressed: onLeave),
      ],
    );
  }
}

class _HistoryPicker extends ConsumerStatefulWidget {
  final VoidCallback onDone;
  const _HistoryPicker({required this.onDone});

  @override
  ConsumerState<_HistoryPicker> createState() => _HistoryPickerState();
}

class _HistoryPickerState extends ConsumerState<_HistoryPicker> {
  List<Room> _rooms = <Room>[];
  final Set<String> _selected = <String>{};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTime _when(Room r) => r.settledAt ?? r.createdAt;

  Future<void> _load() async {
    final List<Room> list =
        await ref.read(roomStoreProvider).loadSettledRooms();
    list.sort((a, b) => _when(b).compareTo(_when(a)));
    if (!mounted) return;
    final GroupStatus status = GroupStatus.of(ref.read(groupSettingsProvider));
    setState(() {
      _selected.addAll(list.where(status.isEligible).map((r) => r.id));
      _rooms = list;
      _loading = false;
    });
  }

  Future<void> _continue() async {
    final repo = ref.read(roomRepositoryProvider);
    // The picker is authoritative: selected -> true, everything else -> false.
    for (final Room r in _rooms) {
      final bool want = _selected.contains(r.id);
      if (want ? r.addToGroup != true : r.addToGroup != false) {
        await repo.updateSettled(r, (x) => x.addToGroup = want);
      }
    }
    ref.read(groupSyncProvider).run();
    if (mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    if (_loading) return const Center(child: CircularProgressIndicator());
    final bool allSelected =
        _rooms.isNotEmpty && _selected.length == _rooms.length;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(t.groupPickerTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(t.groupPickerBody,
                  style: TextStyle(color: palette.muted, fontSize: 13)),
            ],
          ),
        ),
        if (_rooms.isEmpty)
          Expanded(
            child: Center(
              child: Text(t.groupPickerEmpty,
                  style: TextStyle(color: palette.muted)),
            ),
          )
        else ...<Widget>[
          CheckboxListTile(
            title: Text(t.groupSelectAll),
            value: allSelected,
            onChanged: (v) => setState(() {
              _selected.clear();
              if (v == true) _selected.addAll(_rooms.map((r) => r.id));
            }),
          ),
          Expanded(
            child: ListView(
              children: <Widget>[
                for (final Room r in _rooms)
                  CheckboxListTile(
                    key: ValueKey<String>('pick-${r.id}'),
                    title: Text(
                        '${_date(_when(r).toLocal())} · #${r.code}'),
                    subtitle: Text(r.players.map((p) => p.name).join(', '),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    value: _selected.contains(r.id),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _selected.add(r.id);
                      } else {
                        _selected.remove(r.id);
                      }
                    }),
                  ),
              ],
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.all(16),
          child: PrimaryButton(label: t.groupContinue, onPressed: _continue),
        ),
      ],
    );
  }

  String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
