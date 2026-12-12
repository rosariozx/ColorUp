import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../providers/currency_provider.dart';
import '../services/edit_draft.dart';
import '../services/host_view.dart';
import '../services/room_defaults.dart';
import '../services/room_repository.dart';
import '../theme/app_palette.dart';
import '../widgets/app_card.dart';
import '../widgets/branded_loader.dart';
import '../widgets/buy_in_pill.dart';
import '../widgets/currency_picker_button.dart';
import '../widgets/host_hero.dart';
import '../widgets/player_roster_row.dart';
import '../widgets/room_code_card.dart';
import '../widgets/primary_button.dart';
import '../widgets/wifi_error_panel.dart';
import '../widgets/your_numbers_form.dart';

String _localizedRoomError(AppLocalizations t, RoomError e) {
  switch (e.code) {
    case RoomErrorCode.roomNotFound:
      return t.roomErrorRoomNotFound;
    case RoomErrorCode.roomClosed:
      return t.roomErrorRoomClosed;
    case RoomErrorCode.roomAlreadySettled:
      return t.roomErrorRoomAlreadySettled;
    case RoomErrorCode.nameInvalid:
      return t.roomErrorNameInvalid;
    case RoomErrorCode.nameTaken:
      return t.roomErrorNameTaken;
    case RoomErrorCode.playerNotInRoom:
      return t.roomErrorPlayerNotInRoom;
    case RoomErrorCode.buyInCountInvalid:
      return t.roomErrorBuyInCountInvalid;
    case RoomErrorCode.remainingChipsInvalid:
      return t.roomErrorRemainingChipsInvalid;
    case RoomErrorCode.codeGenerationFailed:
      return t.roomErrorCodeGenerationFailed;
    case RoomErrorCode.notEnoughActivePlayers:
      return t.roomErrorNotEnoughActivePlayers;
    case RoomErrorCode.conservationFailed:
      final delta = e.extras?['delta'] as int? ?? 0;
      return t.roomErrorConservationFailed(delta);
  }
}

/// The host's live game screen. With a [draft], the same screen edits a copy
/// of a settled game instead: no server, QR or polling, and Settle becomes
/// Recalculate, which replaces the saved result and pops it as the route's
/// result. Back pops null and never deletes anything.
class HostScreen extends ConsumerStatefulWidget {
  final EditDraft? draft;
  const HostScreen({super.key, this.draft});
  @override
  ConsumerState<HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends ConsumerState<HostScreen> {
  static const Duration _rosterPollInterval = Duration(seconds: 3);

  String? joinUrl;
  String? error;
  // With players in the room the QR hides behind a compact card until asked.
  bool _showQr = false;
  Timer? _rosterPoll;
  Timer? _connectTimeout;

  // Add-player card state.
  String? _addError;
  int _addFormGen = 0;
  bool _addOpen = false;
  final GlobalKey _addCardKey = GlobalKey();

  EditDraft? get _draft => widget.draft;
  bool get _editing => widget.draft != null;

  /// Repository for every read and mutation on this screen: the draft's own
  /// store-less repo in edit mode, the real one otherwise.
  RoomRepository get _repo =>
      _draft?.repo ?? ref.read(roomRepositoryProvider);

  String? get _code => _draft?.code ?? ref.read(hostSessionProvider).code;

  /// Re-reads the room after a mutation.
  void _refresh() {
    if (_editing) {
      if (mounted) setState(() {});
    } else {
      ref.read(hostSessionProvider.notifier).bump();
    }
  }

  @override
  void initState() {
    super.initState();
    if (_editing) return;
    WakelockPlus.enable();
    // Covers the restored-room path too, where main() swallowed a start error.
    Future.microtask(_ensureServerThenResolve);
    _rosterPoll = Timer.periodic(_rosterPollInterval, (_) {
      if (!mounted) return;
      ref.read(hostSessionProvider.notifier).bump();
    });
  }

  @override
  void dispose() {
    _rosterPoll?.cancel();
    _connectTimeout?.cancel();
    if (!_editing) WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _resolveJoinUrl() async {
    final String? code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    final int? port = ref.read(embeddedServerProvider).port;
    if (port == null) {
      // The server never bound, so there is no join URL to build. Guests can't
      // join, but the host can still add players by hand -- show the error with
      // a retry instead of spinning on the loader forever.
      if (!mounted) return;
      setState(() => error = AppLocalizations.of(context).errorNoWifi);
      return;
    }
    _connectTimeout?.cancel();
    _connectTimeout = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      if (joinUrl == null && error == null) {
        setState(() => error = AppLocalizations.of(context).errorNoWifi);
      }
    });
    final String? ip = await ref.read(networkInfoProvider).getLanIp();
    if (!mounted) return;
    _connectTimeout?.cancel();
    if (ip == null) {
      setState(() => error = AppLocalizations.of(context).errorNoWifi);
      return;
    }
    setState(() => joinUrl = 'http://$ip:$port/r/$code');
  }

  void _retryConnect() {
    setState(() => error = null);
    Future.microtask(_ensureServerThenResolve);
  }

  /// Starts the embedded server if it isn't already listening, then resolves
  /// the join URL. Retrying has to cover a failed bind too, not just a missing
  /// LAN address, or the host can never recover without restarting the app.
  Future<void> _ensureServerThenResolve() async {
    final server = ref.read(embeddedServerProvider);
    if (server.port == null) {
      try {
        await server.start();
      } catch (_) {}
    }
    if (!mounted) return;
    await _resolveJoinUrl();
  }

  void _openAddForm() {
    setState(() => _addOpen = true);
    // The form opens below the roster; bring it into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? card = _addCardKey.currentContext;
      if (card == null) return;
      Scrollable.ensureVisible(card,
          duration: const Duration(milliseconds: 250),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    });
  }

  Future<void> _addPlayer(String name, int buyIns, int chips) async {
    final String? code = _code;
    if (code == null) return;
    final AppLocalizations t = AppLocalizations.of(context);
    final RoomDefaults defaults = ref.read(roomDefaultsProvider);
    try {
      final RoomRepository repo = _repo;
      await repo.joinRoom(code: code, name: name);
      await repo.submitPlayer(
          code: code, name: name, buyInCount: buyIns, remainingChips: chips);
      if (!_editing && defaults.hostName.isEmpty) {
        await defaults.saveHostName(name);
      }
      if (!mounted) return;
      setState(() {
        _addError = null;
        _addFormGen += 1;
        _addOpen = false;
      });
      _refresh();
    } on RoomError catch (e) {
      if (!mounted) return;
      setState(() => _addError = _localizedRoomError(t, e));
    }
  }

  String? _addNamePrefill(Room room) {
    final String hostName = ref.read(roomDefaultsProvider).hostName;
    if (hostName.isEmpty) return null;
    final bool alreadyIn = room.players.any((p) => p.name == hostName);
    return alreadyIn ? null : hostName;
  }

  Future<void> _editGuest(String playerName) async {
    final String? code = _code;
    if (code == null) return;
    // Re-read a fresh snapshot: the guest may have re-submitted from their
    // browser since this row was last built, so prefill from current values.
    final Room? room = _repo.snapshot(code);
    if (room == null) return;
    Player? fresh;
    for (final Player p in room.players) {
      if (p.name == playerName) fresh = p;
    }
    if (fresh == null) return;
    final Player p = fresh;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 18,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              AppLocalizations.of(ctx).editPlayerSheetTitle(p.name),
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            YourNumbersForm(
              initialName: p.name,
              nameLocked: true,
              initialBuyIns: p.submission?.buyInCount ?? 1,
              initialChips: p.submission?.remainingChips,
              config: room.config,
              submitLabel: AppLocalizations.of(ctx).buttonUpdate,
              onSubmit: (name, buyIns, chips) async {
                await _repo.submitPlayer(
                      code: code,
                      name: p.name,
                      buyInCount: buyIns,
                      remainingChips: chips,
                    );
                _refresh();
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _removePlayer(String name) async {
    final String? code = _code;
    if (code == null) return;
    await _repo.removePlayer(code: code, name: name);
    _refresh();
  }

  Future<void> _settle({bool override = false}) async {
    final String? code = _code;
    if (code == null) return;
    final AppLocalizations t = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await _repo.settleRoom(code: code, override: override);
      if (_editing) {
        await _commitEdit(messenger, t);
        return;
      }
      ref.read(hostSessionProvider.notifier).bump();
      if (mounted) context.go('/result');
    } on RoomError catch (e) {
      if (!mounted) return;
      if (e.code == RoomErrorCode.conservationFailed) {
        final int delta = e.extras?['delta'] as int? ?? 0;
        _showOverridePrompt(delta);
      } else {
        // Surface as a snackbar — the screen's `error` field is for the
        // Wi-Fi/connection panel; reusing it here would mis-render
        // WifiErrorPanel with a misleading Retry.
        messenger.showSnackBar(
          SnackBar(content: Text(_localizedRoomError(t, e))),
        );
      }
    }
  }

  /// Edit mode: the draft just settled. Write it over the saved game and pop
  /// the updated room. On failure, reopen the draft so Recalculate can retry.
  Future<void> _commitEdit(
      ScaffoldMessengerState messenger, AppLocalizations t) async {
    final EditDraft draft = _draft!;
    try {
      final Room updated = await ref
          .read(roomRepositoryProvider)
          .replaceSettled(original: draft.original, edited: draft.room);
      if (mounted) Navigator.of(context).pop(updated);
    } catch (e) {
      draft.reopen();
      if (!mounted) return;
      setState(() {});
      messenger.showSnackBar(SnackBar(
        content: Text(e is RoomError ? _localizedRoomError(t, e) : '$e'),
      ));
    }
  }

  /// Edit mode back (app-bar arrow or system gesture). Leaves without saving;
  /// confirms only when something changed. Never deletes the game.
  Future<void> _backFromEdit() async {
    if (_draft!.hasChanges) {
      final AppLocalizations t = AppLocalizations.of(context);
      final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
      final bool? discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(t.dialogDiscardEditsTitle),
          content: Text(t.dialogDiscardEditsBody),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(t.buttonCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: palette.loss),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(t.buttonDiscard),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _showOverridePrompt(int delta) {
    final AppLocalizations t = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.roomErrorConservationFailed(delta)),
        content: Text(t.dialogOverrideBody),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(t.buttonCancel)),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _settle(override: true);
            },
            child: Text(t.buttonOverride),
          ),
        ],
      ),
    );
  }

  /// Back from the host screen. Prompts whether to discard the room.
  /// "Discard" removes the room and returns to the Hub; "Cancel" (or a tap
  /// outside) stays on the host screen — the room keeps running. To step away
  /// without ending it, the host just leaves the app open / backgrounds it;
  /// the Resume banner only reappears after a kill + relaunch.
  Future<void> _back() async {
    if (_editing) return _backFromEdit();
    final AppLocalizations t = AppLocalizations.of(context);
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    final bool? discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.dialogDiscardTitle),
        content: Text(t.dialogDiscardBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t.buttonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: palette.loss),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.buttonDiscard),
          ),
        ],
      ),
    );
    // Only "Discard" leaves; Cancel (false) and dismiss (null) stay put.
    if (discard != true || !mounted) return;
    final String? code = ref.read(hostSessionProvider).code;
    if (code != null) {
      await ref.read(roomRepositoryProvider).removeRoom(code);
    }
    ref.read(hostSessionProvider.notifier).clear();
    if (mounted) context.go('/');
  }

  Future<void> _onCurrencyPicked(CurrencySymbol? choice) async {
    await ref.read(currencyPreferenceProvider.notifier).set(choice);
    final String? code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    final CurrencySymbol effective = ref.read(effectiveCurrencyProvider);
    await ref.read(roomRepositoryProvider)
        .updateRoomCurrency(code: code, symbol: effective);
    if (!mounted) return;
    ref.read(hostSessionProvider.notifier).bump();
  }

  void _copyLink() {
    if (joinUrl != null) Clipboard.setData(ClipboardData(text: joinUrl!));
  }

  void _shareLink() {
    if (joinUrl == null) return;
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    final Rect origin = (box != null && box.hasSize)
        ? box.localToGlobal(Offset.zero) & box.size
        : const Rect.fromLTWH(0, 0, 1, 1);
    Share.share(joinUrl!, sharePositionOrigin: origin);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final bool editing = _editing;
    // Edit mode rebuilds via setState; only the live screen follows the
    // session tick.
    if (!editing) ref.watch(hostSessionProvider);
    final String? code = _code;
    final Room? room = code == null ? null : _repo.snapshot(code);
    if (room == null) {
      return Scaffold(body: Center(child: Text(t.errorNoActiveRoom)));
    }

    final List<Player> roster = rosterForDisplay(room, hostName: null);
    final SubmissionProgress prog = submissionProgress(room, hostName: null);
    final String hostName = ref.read(roomDefaultsProvider).hostName;
    final HostReconciliation rec = hostReconciliation(room);
    final int activeSubmissions = room.players
        .where((p) => p.submission != null && !p.submission!.markedAbsent)
        .length;
    final bool canSettle = activeSubmissions >= 2;
    final String configLabel =
        t.configPillLabel(room.config.startingAmount, buyInPriceLabel(room.config));

    final Widget scaffold = Scaffold(
      appBar: AppBar(
        title: Text(editing ? t.editResultTitle : t.appTitle),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _back,
        ),
        actions: <Widget>[
          if (!editing) CurrencyPickerButton(onPicked: _onCurrencyPicked),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            if (editing)
              const SizedBox.shrink()
            else if (joinUrl != null && roster.isNotEmpty && !_showQr)
              RoomCodeCard(
                code: room.code,
                configLabel: configLabel,
                onShowQr: () => setState(() => _showQr = true),
              )
            else if (joinUrl != null) ...<Widget>[
              HostHero(
                code: room.code,
                joinUrl: joinUrl!,
                configLabel: configLabel,
                onCopy: _copyLink,
                onShare: _shareLink,
              ),
              if (roster.isNotEmpty)
                TextButton(
                  key: const Key('hideQr'),
                  onPressed: () => setState(() => _showQr = false),
                  child: Text(t.buttonHideQr),
                ),
            ]
            else if (error != null)
              WifiErrorPanel(message: error!, onRetry: _retryConnect)
            else
              BrandedLoader(messages: <String>[
                t.loaderStartingRoom,
                t.loaderFindingWifi,
              ]),
            if (!editing) const SizedBox(height: 16),

            // Roster header + progress
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(t.rosterTitle(roster.length),
                      style: theme.textTheme.titleMedium),
                ),
                if (roster.isNotEmpty) const BuyInsLegend(),
                if (!editing)
                  TextButton(
                    onPressed: () =>
                        ref.read(hostSessionProvider.notifier).bump(),
                    child: Text(t.buttonRefresh),
                  ),
              ],
            ),
            if (prog.active > 0) ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: prog.entered / prog.active,
                        minHeight: 6,
                        backgroundColor: palette.surfaceAlt,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(palette.win),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    t.progressNOfM(prog.entered, prog.active),
                    style: TextStyle(fontSize: 11, color: palette.muted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],

            // Roster list
            if (roster.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: <Widget>[
                    Text(t.rosterEmpty, style: TextStyle(color: palette.muted)),
                    if (!editing) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        t.playersAppearAutomatically,
                        style: TextStyle(fontSize: 11, color: palette.muted),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < roster.length; i++) ...<Widget>[
                      if (i > 0) Divider(height: 1, color: palette.border),
                      PlayerRosterRow(
                        player: roster[i],
                        config: room.config,
                        isHost:
                            hostName.isNotEmpty && roster[i].name == hostName,
                        onEdit: () => _editGuest(roster[i].name),
                        onRemove: () => _removePlayer(roster[i].name),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 12),

            // Add player: a button until tapped, so the roster stays primary.
            if (!_addOpen)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('addPlayerButton'),
                  onPressed: _openAddForm,
                  icon: const Icon(Icons.person_add_alt_1, size: 18),
                  label: Text(t.addPlayerTitle),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: palette.border),
                  ),
                ),
              )
            else
              AppCard(
                key: _addCardKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            t.addPlayerTitle,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          tooltip: t.buttonCancel,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() {
                            _addOpen = false;
                            _addError = null;
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    KeyedSubtree(
                      key: ValueKey<int>(_addFormGen),
                      child: YourNumbersForm(
                        initialName: _addNamePrefill(room),
                        nameLocked: false,
                        initialBuyIns: 1,
                        config: room.config,
                        softMaxChips: room.config.startingAmount * 50,
                        submitLabel: t.buttonAddToRoster,
                        errorText: _addError,
                        onSubmit: _addPlayer,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
      bottomNavigationBar: _SettleBar(
        rec: rec,
        showRec: activeSubmissions > 0,
        settleLabel: editing ? t.buttonRecalculate : t.buttonSettle,
        helper: canSettle ? t.settleHelpReady : t.settleHelpWaiting,
        onSettle: canSettle ? () => _settle() : null,
      ),
    );
    if (!editing) return scaffold;
    // The system back gesture must go through the same discard check as the
    // app-bar arrow, and must never fall through to live-mode removeRoom.
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _backFromEdit();
      },
      child: scaffold,
    );
  }
}

class _ReconciliationLine extends StatelessWidget {
  final HostReconciliation rec;
  const _ReconciliationLine({required this.rec});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final bool ok = rec.balanced;
    final Color fg = ok ? palette.win : const Color(0xFFB45309);
    final Color bg = ok
        ? palette.win.withValues(alpha: 0.10)
        : const Color(0xFFB45309).withValues(alpha: 0.10);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            t.chipsOnTable,
            style: TextStyle(
                fontSize: 12.5, color: fg, fontWeight: FontWeight.w500),
          ),
          Text(
            ok
                ? '${rec.enteredChips} / ${rec.expectedChips} ✓'
                : '${rec.enteredChips} / ${rec.expectedChips} · ${t.offByN(rec.deltaChips.abs())}',
            style: TextStyle(
                fontFamily: 'DMMono',
                fontSize: 12.5,
                color: fg,
                fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Pinned bottom action bar: reconciliation line + Settle + helper, so Settle
/// stays reachable no matter how long the roster scrolls.
class _SettleBar extends StatelessWidget {
  final HostReconciliation rec;
  final bool showRec;
  final String settleLabel;
  final String helper;
  final VoidCallback? onSettle;
  const _SettleBar({
    required this.rec,
    required this.showRec,
    required this.settleLabel,
    required this.helper,
    required this.onSettle,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (showRec) ...<Widget>[
                _ReconciliationLine(rec: rec),
                const SizedBox(height: 12),
              ],
              PrimaryButton(label: settleLabel, onPressed: onSettle),
              const SizedBox(height: 4),
              Text(
                helper,
                style: TextStyle(color: palette.muted, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

