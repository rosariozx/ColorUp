import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../format.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../providers/currency_provider.dart';
import '../services/host_view.dart';
import '../services/room_repository.dart';
import '../theme/app_palette.dart';
import '../widgets/app_card.dart';
import '../widgets/branded_loader.dart';
import '../widgets/currency_picker_button.dart';
import '../widgets/host_hero.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/player_roster_row.dart';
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

class HostScreen extends ConsumerStatefulWidget {
  const HostScreen({super.key});
  @override
  ConsumerState<HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends ConsumerState<HostScreen> {
  static const Duration _rosterPollInterval = Duration(seconds: 3);

  String? joinUrl;
  String? error;
  bool _leaving = false;
  Timer? _rosterPoll;
  Timer? _connectTimeout;

  // Host-as-player state.
  String? _myName;
  bool _editingMyCard = true;
  String? _myCardError;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    Future.microtask(_resolveJoinUrl);
    _rosterPoll = Timer.periodic(_rosterPollInterval, (_) {
      if (!mounted) return;
      ref.read(hostSessionProvider.notifier).bump();
    });
  }

  @override
  void dispose() {
    _rosterPoll?.cancel();
    _connectTimeout?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _resolveJoinUrl() async {
    final String? code = ref.read(hostSessionProvider).code;
    final int? port = ref.read(embeddedServerProvider).port;
    if (code == null || port == null) return;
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
    Future.microtask(_resolveJoinUrl);
  }

  Future<void> _submitMyCard(String name, int buyIns, int chips) async {
    final String? code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    final AppLocalizations t = AppLocalizations.of(context);
    try {
      final RoomRepository repo = ref.read(roomRepositoryProvider);
      if (_myName == null) {
        await repo.joinRoom(code: code, name: name);
      }
      await repo.submitPlayer(
        code: code,
        name: _myName ?? name,
        buyInCount: buyIns,
        remainingChips: chips,
      );
      if (!mounted) return;
      setState(() {
        _myName = _myName ?? name;
        _editingMyCard = false;
        _myCardError = null;
      });
      ref.read(hostSessionProvider.notifier).bump();
    } on RoomError catch (e) {
      if (!mounted) return;
      setState(() => _myCardError = _localizedRoomError(t, e));
    }
  }

  Future<void> _editGuest(String playerName) async {
    final String? code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    // Re-read a fresh snapshot: the guest may have re-submitted from their
    // browser since this row was last built, so prefill from current values.
    final Room? room = ref.read(roomRepositoryProvider).snapshot(code);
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
              "Edit ${p.name}'s numbers", // TODO(i18n)
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            YourNumbersForm(
              initialName: p.name,
              nameLocked: true,
              initialBuyIns: p.submission?.buyInCount ?? 1,
              initialChips: p.submission?.remainingChips,
              config: room.config,
              submitLabel: 'Update', // TODO(i18n)
              onSubmit: (name, buyIns, chips) async {
                await ref.read(roomRepositoryProvider).submitPlayer(
                      code: code,
                      name: p.name,
                      buyInCount: buyIns,
                      remainingChips: chips,
                    );
                ref.read(hostSessionProvider.notifier).bump();
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _markAbsent(String name) async {
    final String code = ref.read(hostSessionProvider).code!;
    await ref.read(roomRepositoryProvider).markAbsent(code: code, name: name);
    ref.read(hostSessionProvider.notifier).bump();
  }

  Future<void> _settle({bool override = false}) async {
    final String? code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    final AppLocalizations t = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(roomRepositoryProvider)
          .settleRoom(code: code, override: override);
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

  Future<void> _leaveRoom() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    try {
      final AppLocalizations t = AppLocalizations.of(context);
      final String? code = ref.read(hostSessionProvider).code;
      final Room? room = code == null
          ? null
          : ref.read(roomRepositoryProvider).snapshot(code);
      final bool hasPlayers = room?.players.isNotEmpty ?? false;
      bool confirmed = !hasPlayers;
      if (hasPlayers) {
        final bool? result = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(t.dialogDiscardTitle),
            content: Text(t.dialogDiscardBody),
            actions: <Widget>[
              TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(t.buttonCancel)),
              FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(t.buttonDiscard)),
            ],
          ),
        );
        confirmed = result == true;
      }
      if (!confirmed || !mounted) return;
      if (code != null) {
        await ref.read(roomRepositoryProvider).removeRoom(code);
      }
      ref.read(hostSessionProvider.notifier).clear();
      if (mounted) context.go('/');
    } finally {
      if (mounted) setState(() => _leaving = false);
    }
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
    final session = ref.watch(hostSessionProvider);
    final String? code = session.code;
    final Room? room =
        code == null ? null : ref.read(roomRepositoryProvider).snapshot(code);
    if (room == null) {
      return Scaffold(body: Center(child: Text(t.errorNoActiveRoom)));
    }

    final List<Player> roster = rosterForDisplay(room, hostName: _myName);
    final SubmissionProgress prog =
        submissionProgress(room, hostName: _myName);
    final HostReconciliation rec = hostReconciliation(room);
    final int activeSubmissions = room.players
        .where((p) => p.submission != null && !p.submission!.markedAbsent)
        .length;
    final bool canSettle = activeSubmissions >= 2;
    final String configLabel =
        '${room.config.startingAmount} chips · ${buyInPriceLabel(room.config)} buy-in'; // TODO(i18n)

    return Scaffold(
      appBar: AppBar(
        title: Text(t.appTitle),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _leaving ? null : _leaveRoom,
        ),
        actions: <Widget>[
          CurrencyPickerButton(onPicked: _onCurrencyPicked),
          const LanguagePickerButton(),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            if (joinUrl != null)
              HostHero(
                code: room.code,
                joinUrl: joinUrl!,
                configLabel: configLabel,
                onCopy: _copyLink,
                onShare: _shareLink,
              )
            else if (error != null)
              WifiErrorPanel(message: error!, onRetry: _retryConnect)
            else
              const BrandedLoader(messages: <String>[
                'Starting your room…', // TODO(i18n)
                'Finding your Wi-Fi address…', // TODO(i18n)
              ]),
            const SizedBox(height: 16),

            // Your numbers card
            AppCard(
              child: _editingMyCard
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'YOUR NUMBERS', // TODO(i18n)
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        YourNumbersForm(
                          initialName: _myName,
                          nameLocked: _myName != null,
                          initialBuyIns: _mySubmission(room)?.buyInCount ?? 1,
                          initialChips: _mySubmission(room)?.remainingChips,
                          config: room.config,
                          submitLabel:
                              _myName == null ? 'Save' : 'Update', // TODO(i18n)
                          errorText: _myCardError,
                          onSubmit: _submitMyCard,
                        ),
                      ],
                    )
                  : _MySummary(
                      room: room,
                      myName: _myName!,
                      onEdit: () => setState(() {
                        _editingMyCard = true;
                        _myCardError = null;
                      }),
                    ),
            ),
            const SizedBox(height: 18),

            // Roster header + progress
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(t.rosterTitle(roster.length),
                      style: theme.textTheme.titleMedium),
                ),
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
                    '${prog.entered} of ${prog.active} in', // TODO(i18n)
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
                    const SizedBox(height: 4),
                    Text(
                      'Players appear here automatically — no need to refresh.', // TODO(i18n)
                      style: TextStyle(fontSize: 11, color: palette.muted),
                      textAlign: TextAlign.center,
                    ),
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
                        onEdit: () => _editGuest(roster[i].name),
                        onAbsent: () => _markAbsent(roster[i].name),
                      ),
                    ],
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
        settleLabel: t.buttonSettle,
        helper: canSettle ? t.settleHelpReady : t.settleHelpWaiting,
        onSettle: canSettle ? () => _settle() : null,
      ),
    );
  }

  PlayerSubmission? _mySubmission(Room room) {
    if (_myName == null) return null;
    for (final Player p in room.players) {
      if (p.name == _myName) return p.submission;
    }
    return null;
  }
}

class _ReconciliationLine extends StatelessWidget {
  final HostReconciliation rec;
  const _ReconciliationLine({required this.rec});

  @override
  Widget build(BuildContext context) {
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
            'Chips on table', // TODO(i18n)
            style: TextStyle(
                fontSize: 12.5, color: fg, fontWeight: FontWeight.w500),
          ),
          Text(
            ok
                ? '${rec.enteredChips} / ${rec.expectedChips} ✓'
                : '${rec.enteredChips} / ${rec.expectedChips} · off by ${rec.deltaChips.abs()}', // TODO(i18n)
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

class _MySummary extends StatelessWidget {
  final Room room;
  final String myName;
  final VoidCallback onEdit;
  const _MySummary(
      {required this.room, required this.myName, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    Player? me;
    for (final Player p in room.players) {
      if (p.name == myName) me = p;
    }
    final PlayerSubmission? s = me?.submission;
    double? net;
    String sub = 'Waiting'; // TODO(i18n)
    if (s != null && !s.markedAbsent) {
      sub = '${s.buyInCount} buy-in(s) · ${s.remainingChips} chips'; // TODO(i18n)
      net = (s.remainingChips - s.buyInCount * room.config.startingAmount) /
          room.config.chipsPerUnit;
    }
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'YOUR NUMBERS', // TODO(i18n)
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(myName,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 15)),
              Text(sub, style: TextStyle(fontSize: 11, color: palette.muted)),
            ],
          ),
        ),
        if (net != null)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(
              formatSigned(net, room.config.currencySymbol),
              style: TextStyle(
                fontFamily: 'DMMono',
                fontWeight: FontWeight.w700,
                color: net >= 0 ? palette.win : palette.loss,
              ),
            ),
          ),
        TextButton(
            onPressed: onEdit,
            child: const Text('Edit')), // TODO(i18n)
      ],
    );
  }
}
