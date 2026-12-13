import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/group_api.dart';
import '../../theme/app_palette.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/group_ui.dart';
import 'owner_common.dart';

/// The owner's manual seasons: delete (confirmed) and New season (bottom
/// sheet → preview of the games that move → start).
class OwnerSeasonsScreen extends ConsumerStatefulWidget {
  const OwnerSeasonsScreen({super.key});

  @override
  ConsumerState<OwnerSeasonsScreen> createState() => _OwnerSeasonsState();
}

class _OwnerSeasonsState extends ConsumerState<OwnerSeasonsScreen>
    with OwnerPage<OwnerSeasonsScreen> {
  bool _loading = true;
  bool _loadFailed = false;
  List<OwnerJson> _seasons = <OwnerJson>[];

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Future<void> reload() async {
    final OwnerResult r = await callOwner((a) => a.statsFor());
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadFailed = !r.ok;
      if (r.ok) _seasons = manualSeasons(ownerList(r.map['seasons']));
    });
  }

  Future<void> _delete(OwnerJson s) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final bool ok = await confirmAction(context,
        title: t.groupSeasonDeleteTitle('${s['name']}'),
        body: t.groupSeasonDeleteBody,
        confirmLabel: t.groupSeasonDelete);
    // The list only changes when the server confirms (reload on success).
    if (!ok || !mounted) return;
    await runOwnerAction((a) => a.deleteSeason('${s['id']}'));
  }

  Future<void> _newSeason() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _NewSeasonSheet(onPreview: _previewAndStart),
    );
  }

  /// Previews [name] from [date], then starts it if the owner confirms.
  /// True when the season was started; false when a call failed; null when
  /// the owner cancelled. [sheetOpen] says whether the sheet is still up;
  /// once it was closed nothing more is shown.
  Future<bool?> _previewAndStart(
      String name, String date, bool Function() sheetOpen) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final OwnerResult r = await callOwner((a) => a.previewSeason(name, date));
    if (!mounted || !sheetOpen()) return null;
    if (!r.ok) return false;
    final List<OwnerJson> moves = ownerList(r.map['moves']);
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
                        for (final OwnerJson m in moves)
                          ListTile(
                            dense: true,
                            title: Text('${m['date']}'),
                            subtitle: Text(ownerNames(m['players'])),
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
    if (!go || !mounted) return null;
    final OwnerResult added = await callOwner((a) => a.addSeason(name, date));
    if (!mounted) return null;
    if (!added.ok) return false;
    await reload();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    return OwnerPageScaffold(
      title: t.groupSeasons,
      loading: _loading,
      children: <Widget>[
        if (_loadFailed) ...<Widget>[
          const SizedBox(height: 12),
          OwnerLoadFailedBanner(onRetry: reload),
        ],
        SectionLabel(t.groupSeasons),
        if (_seasons.isEmpty)
          InfoText(t.groupSeasonsNone)
        else
          GroupCard(children: <Widget>[
            for (final OwnerJson s in _seasons)
              ActionRow(
                title: '${s['name']}',
                trailing: PillButton(
                  key: ValueKey<String>('del-season-${s['id']}'),
                  label: t.groupSeasonDelete,
                  kind: PillKind.danger,
                  onPressed: () => _delete(s),
                ),
              ),
          ]),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: PillButton(
            label: t.groupNewSeason,
            kind: PillKind.filled,
            onPressed: _newSeason,
          ),
        ),
      ],
    );
  }
}

/// Name + start date + Preview. Stays open while previewing; closes once
/// the season is started.
class _NewSeasonSheet extends StatefulWidget {
  final Future<bool?> Function(
      String name, String date, bool Function() sheetOpen) onPreview;
  const _NewSeasonSheet({required this.onPreview});

  @override
  State<_NewSeasonSheet> createState() => _NewSeasonSheetState();
}

class _NewSeasonSheetState extends State<_NewSeasonSheet> {
  final TextEditingController _name = TextEditingController();
  DateTime _date = DateTime.now();
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime? d = await showDatePicker(
        context: context,
        initialDate: _date,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100));
    if (d != null && mounted) setState(() => _date = d);
  }

  Future<void> _preview() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    final bool? done = await widget.onPreview(
        _name.text.trim(), ownerDate(_date), () => mounted);
    if (!mounted) return;
    if (done == true) return Navigator.pop(context);
    setState(() {
      _busy = false;
      _failed = done == false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool empty = _name.text.trim().isEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          18, 0, 18, 18 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(t.groupNewSeason, style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey<String>('season-name'),
            controller: _name,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: t.groupSeasonName),
          ),
          const SizedBox(height: 12),
          GroupCard(children: <Widget>[
            NavRow(
              title: t.groupSeasonStarts(ownerDate(_date)),
              onTap: _pickDate,
            ),
          ]),
          if (_failed)
            InfoText(t.groupActionFailed,
                color: theme.extension<AppPalette>()!.loss),
          const SizedBox(height: 16),
          PillButton(
            label: t.groupSeasonPreview,
            kind: PillKind.filled,
            onPressed: empty || _busy ? null : _preview,
          ),
        ],
      ),
    );
  }
}
