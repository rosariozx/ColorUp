import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../services/past_names.dart';
import '../theme/app_palette.dart';
import 'your_numbers_form.dart';

/// Opens [child] in the host screen's bottom sheet.
Future<void> showPlayerSheet(BuildContext context, Widget child) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => child,
    );

/// Title and body of a player sheet. Scrolls, and stays clear of the keyboard
/// and the bottom safe area.
class _SheetFrame extends StatelessWidget {
  final ScrollController controller;
  final String title;
  final List<Widget> children;
  const _SheetFrame({
    required this.controller,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// Scrolls to the form's error line, which sits below the submit button.
void _showBottom(ScrollController controller) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (controller.hasClients) {
      controller.jumpTo(controller.position.maxScrollExtent);
    }
  });
}

/// Types players in one after another: stays open after each add.
class AddPlayerSheet extends StatefulWidget {
  final RoomConfig config;

  /// Settled games, newest first, for the past-name chips.
  final Future<List<Room>> pastGames;

  /// Who is in the room right now.
  final List<Player> Function() players;

  /// Prefill for the next player's name, if any.
  final String? Function() initialName;

  /// Adds the player. Returns the message to show if that failed.
  final Future<String?> Function(String name, int buyIns, int chips) onAdd;

  /// The joined group's player names as cached, shown at once.
  final List<String> initialGroupNames;

  /// The group's names freshly fetched; replace [initialGroupNames] when
  /// they arrive.
  final Future<List<String>>? groupNames;

  const AddPlayerSheet({
    super.key,
    required this.config,
    required this.pastGames,
    this.initialGroupNames = const <String>[],
    this.groupNames,
    required this.players,
    required this.initialName,
    required this.onAdd,
  });

  @override
  State<AddPlayerSheet> createState() => _AddPlayerSheetState();
}

class _AddPlayerSheetState extends State<AddPlayerSheet> {
  final ScrollController _scroll = ScrollController();
  List<Room> _pastGames = const <Room>[];
  late List<String> _groupNames = widget.initialGroupNames;
  String? _added;
  String? _error;
  int _formGen = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.pastGames.then((games) {
      if (mounted) setState(() => _pastGames = games);
    });
    widget.groupNames?.then((names) {
      if (mounted && names.isNotEmpty) setState(() => _groupNames = names);
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _submit(String name, int buyIns, int chips) async {
    if (_busy) return;
    _busy = true;
    final String? error = await widget.onAdd(name, buyIns, chips);
    _busy = false;
    if (!mounted) return;
    setState(() {
      _error = error;
      _added = error == null ? name : null;
      if (error == null) _formGen += 1;
    });
    if (error != null) {
      _showBottom(_scroll);
    } else if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    return _SheetFrame(
      controller: _scroll,
      title: t.addPlayerTitle,
      children: <Widget>[
        if (_added != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              t.addedToRoster(_added!),
              style: TextStyle(fontSize: 13, color: palette.win),
            ),
          ),
        KeyedSubtree(
          key: ValueKey<int>(_formGen),
          child: YourNumbersForm(
            initialName: widget.initialName(),
            nameLabel: t.playerNameLabel,
            nameSuggestions: pastPlayerNames(
              _pastGames,
              exclude: [
                for (final Player p in widget.players()) ...<String>[
                  p.name,
                  ...p.formerNames,
                ],
              ],
              groupNames: _groupNames,
            ),
            config: widget.config,
            softMaxChips: widget.config.startingAmount * 50,
            submitLabel: t.buttonAddToRoster,
            errorText: _error,
            onSubmit: _submit,
          ),
        ),
      ],
    );
  }
}

/// Edits one player's name and numbers; closes once saved. A player with no
/// numbers yet can be renamed alone, by leaving the chips and buy-ins as
/// they are.
class EditPlayerSheet extends StatefulWidget {
  final RoomConfig config;
  final Player player;

  /// Saves the values; null [chips] means the name only. Returns the message
  /// to show if that failed.
  final Future<String?> Function(String name, int buyIns, int? chips) onSave;

  const EditPlayerSheet({
    super.key,
    required this.config,
    required this.player,
    required this.onSave,
  });

  @override
  State<EditPlayerSheet> createState() => _EditPlayerSheetState();
}

class _EditPlayerSheetState extends State<EditPlayerSheet> {
  final ScrollController _scroll = ScrollController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _submit(String name, int buyIns, int? chips) async {
    // Stays busy after a save, so a double tap can't pop twice.
    if (_busy) return;
    _busy = true;
    final String? error = await widget.onSave(name, buyIns, chips);
    if (!mounted) return;
    if (error == null) {
      // Not if the host already swiped the sheet away.
      if (ModalRoute.of(context)!.isCurrent) Navigator.of(context).pop();
      return;
    }
    _busy = false;
    setState(() => _error = error);
    _showBottom(_scroll);
  }

  /// Buy-ins can't be saved without chips, so a changed count keeps the sheet
  /// open rather than being dropped.
  void _submitWithoutChips(String name, int buyIns) {
    if (buyIns == _initialBuyIns) {
      _submit(name, buyIns, null);
      return;
    }
    setState(() => _error = AppLocalizations.of(context).enterRemainingChips);
    _showBottom(_scroll);
  }

  int get _initialBuyIns => widget.player.submission?.buyInCount ?? 1;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final Player p = widget.player;
    return _SheetFrame(
      controller: _scroll,
      title: t.editPlayerSheetTitle(p.name),
      children: <Widget>[
        YourNumbersForm(
          initialName: p.name,
          nameLabel: t.playerNameLabel,
          initialBuyIns: _initialBuyIns,
          initialChips: p.submission?.remainingChips,
          config: widget.config,
          submitLabel: t.buttonUpdate,
          errorText: _error,
          onSubmit: _submit,
          onSubmitWithoutChips:
              p.submission == null ? _submitWithoutChips : null,
        ),
      ],
    );
  }
}
