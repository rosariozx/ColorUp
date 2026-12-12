import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/group_status.dart';
import '../theme/app_palette.dart';

/// "Add to [group]" switch for a settled game. Hidden when no group is joined.
/// Toggling writes `addToGroup` explicitly through the repository, which
/// bumps the revision and triggers sync.
class AddToGroupSwitch extends ConsumerStatefulWidget {
  final Room room;
  const AddToGroupSwitch({super.key, required this.room});

  @override
  ConsumerState<AddToGroupSwitch> createState() => _AddToGroupSwitchState();
}

class _AddToGroupSwitchState extends ConsumerState<AddToGroupSwitch> {
  late bool _value;
  late final GroupStatus _status;

  @override
  void initState() {
    super.initState();
    _status = GroupStatus.of(ref.read(groupSettingsProvider));
    _value = _status.isEligible(widget.room);
  }

  Future<void> _toggle(bool v) async {
    setState(() => _value = v);
    await ref
        .read(roomRepositoryProvider)
        .updateSettled(widget.room, (r) => r.addToGroup = v);
  }

  @override
  Widget build(BuildContext context) {
    if (!_status.isJoined) return const SizedBox.shrink();
    final AppLocalizations t = AppLocalizations.of(context);
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    final String name = _status.groupName ?? t.groupFallbackName;
    final bool showNote = !_value && _status.isUploaded(widget.room);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.groupAddSwitch(name)),
            value: _value,
            onChanged: _toggle,
          ),
          if (showNote)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(t.groupStaysNote,
                  style: TextStyle(color: palette.muted, fontSize: 12.5)),
            ),
        ],
      ),
    );
  }
}
