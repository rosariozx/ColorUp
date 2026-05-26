import 'dart:async';

import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../format.dart';
import '../models/player.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/room_repository.dart';
import '../widgets/labeled_field.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/primary_button.dart';
import '../widgets/room_code_display.dart';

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
  static const _rosterPollInterval = Duration(seconds: 3);

  String? joinUrl;
  String? error;
  bool _leaving = false;
  Timer? _rosterPoll;

  // Host-as-player state.
  final _myNameCtrl = TextEditingController();
  final _myBuyInsCtrl = TextEditingController(text: '1');
  final _myChipsCtrl = TextEditingController();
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
    _myNameCtrl.dispose();
    _myBuyInsCtrl.dispose();
    _myChipsCtrl.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _submitMyCard() async {
    final code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    final name = _myNameCtrl.text.trim();
    final buyIns = int.tryParse(_myBuyInsCtrl.text);
    final chips = int.tryParse(_myChipsCtrl.text);
    if (name.isEmpty || buyIns == null || chips == null) return;

    final t = AppLocalizations.of(context);
    try {
      final repo = ref.read(roomRepositoryProvider);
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

  Future<void> _resolveJoinUrl() async {
    final code = ref.read(hostSessionProvider).code;
    final port = ref.read(embeddedServerProvider).port;
    if (code == null || port == null) return;
    final ip = await ref.read(networkInfoProvider).getLanIp();
    if (!mounted) return;
    if (ip == null) {
      setState(() => error = AppLocalizations.of(context).errorNoWifi);
      return;
    }
    setState(() => joinUrl = 'http://$ip:$port/r/$code');
  }

  Future<void> _settle({bool override = false}) async {
    final code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    try {
      await ref.read(roomRepositoryProvider).settleRoom(code: code, override: override);
      ref.read(hostSessionProvider.notifier).bump();
      if (mounted) context.go('/result');
    } on RoomError catch (e) {
      if (!mounted) return;
      if (e.code == RoomErrorCode.conservationFailed) {
        final delta = e.extras?['delta'] as int? ?? 0;
        _showOverridePrompt(delta);
      } else {
        setState(() => error = _localizedRoomError(AppLocalizations.of(context), e));
      }
    }
  }

  void _showOverridePrompt(int delta) {
    final t = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.roomErrorConservationFailed(delta)),
        content: Text(t.dialogOverrideBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(t.buttonCancel)),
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

  Future<void> _markAbsent(String name) async {
    final code = ref.read(hostSessionProvider).code!;
    await ref.read(roomRepositoryProvider).markAbsent(code: code, name: name);
    ref.read(hostSessionProvider.notifier).bump();
  }

  Future<void> _leaveRoom() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    try {
      final t = AppLocalizations.of(context);
      final code = ref.read(hostSessionProvider).code;
      final room = code == null ? null : ref.read(roomRepositoryProvider).snapshot(code);
      final hasPlayers = (room?.players.isNotEmpty ?? false);
      var confirmed = !hasPlayers;
      if (hasPlayers) {
        final result = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(t.dialogDiscardTitle),
            content: Text(t.dialogDiscardBody),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t.buttonCancel)),
              FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(t.buttonDiscard)),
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

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final session = ref.watch(hostSessionProvider);
    final code = session.code;
    final room = code == null ? null : ref.read(roomRepositoryProvider).snapshot(code);
    if (room == null) return Scaffold(body: Center(child: Text(t.errorNoActiveRoom)));

    final activeSubmissions = room.players
        .where((p) => p.submission != null && !p.submission!.markedAbsent)
        .length;
    final canSettle = activeSubmissions >= 2;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.appTitle),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _leaving ? null : _leaveRoom,
        ),
        actions: const [LanguagePickerButton()],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (joinUrl != null)
              RoomCodeDisplay(code: room.code, joinUrl: joinUrl!)
            else if (error != null)
              Text(error!, style: const TextStyle(color: Colors.redAccent))
            else
              const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 16),
            _ConfigSummary(room: room),
            const SizedBox(height: 16),
            _MyCard(
              editing: _editingMyCard,
              myName: _myName,
              room: room,
              nameCtrl: _myNameCtrl,
              buyInsCtrl: _myBuyInsCtrl,
              chipsCtrl: _myChipsCtrl,
              error: _myCardError,
              onSubmit: _submitMyCard,
              onEdit: () {
                setState(() {
                  _editingMyCard = true;
                  _myCardError = null;
                });
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(t.rosterTitle(room.players.length),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                ),
                TextButton(
                  onPressed: () => ref.read(hostSessionProvider.notifier).bump(),
                  child: Text(t.buttonRefresh),
                ),
              ],
            ),
            if (room.players.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(t.rosterEmpty, style: const TextStyle(color: Colors.white54)),
              )
            else
              ...room.players.map((p) => _PlayerRow(
                    player: p,
                    room: room,
                    onMarkAbsent: () => _markAbsent(p.name),
                  )),
            const SizedBox(height: 16),
            PrimaryButton(label: t.buttonSettle, onPressed: canSettle ? _settle : null),
            const SizedBox(height: 4),
            Text(
              canSettle ? t.settleHelpReady : t.settleHelpWaiting,
              style: const TextStyle(color: Colors.white54, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfigSummary extends StatelessWidget {
  final Room room;
  const _ConfigSummary({required this.room});
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.labelConfig,
              style: const TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Text(t.configSummary(
            room.config.startingAmount,
            room.config.chipsPerUnit.round(),
            room.config.currencySymbol.glyph,
          )),
        ],
      ),
    );
  }
}

class _PlayerRow extends StatelessWidget {
  final Player player;
  final Room room;
  final VoidCallback onMarkAbsent;
  const _PlayerRow({required this.player, required this.room, required this.onMarkAbsent});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final s = player.submission;
    String status;
    double? net;
    if (s == null) {
      status = t.playerStatusWaiting;
    } else if (s.markedAbsent) {
      status = t.playerStatusAbsent;
    } else {
      status = t.playerStatusSubmitted(s.buyInCount, s.remainingChips);
      final chipsIn = s.buyInCount * room.config.startingAmount;
      net = (s.remainingChips - chipsIn) / room.config.chipsPerUnit;
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(player.name, style: const TextStyle(fontWeight: FontWeight.w500)),
                Text(status, style: const TextStyle(fontSize: 12, color: Colors.white54)),
              ],
            ),
          ),
          if (net != null)
            Text(formatSigned(net, room.config.currencySymbol),
                style: const TextStyle(fontFamily: 'Menlo')),
          if (s == null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onMarkAbsent,
              child: Text(t.buttonAbsent, style: const TextStyle(fontSize: 12)),
            ),
          ],
        ],
      ),
    );
  }
}

class _MyCard extends StatelessWidget {
  final bool editing;
  final String? myName;
  final Room room;
  final TextEditingController nameCtrl;
  final TextEditingController buyInsCtrl;
  final TextEditingController chipsCtrl;
  final String? error;
  final Future<void> Function() onSubmit;
  final VoidCallback onEdit;

  const _MyCard({
    required this.editing,
    required this.myName,
    required this.room,
    required this.nameCtrl,
    required this.buyInsCtrl,
    required this.chipsCtrl,
    required this.error,
    required this.onSubmit,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: editing ? _buildForm(context, t) : _buildSummary(context, t),
    );
  }

  Widget _buildForm(BuildContext context, AppLocalizations t) {
    final nameFixed = myName != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t.hostCardTitle,
            style: const TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
        const SizedBox(height: 8),
        LabeledField(
          label: t.hostCardName,
          controller: nameCtrl,
          enabled: !nameFixed,
        ),
        LabeledField(
          label: t.hostCardBuyIns,
          controller: buyInsCtrl,
          numeric: true,
        ),
        LabeledField(
          label: t.hostCardChips,
          controller: chipsCtrl,
          numeric: true,
        ),
        const SizedBox(height: 4),
        PrimaryButton(label: t.buttonSubmit, onPressed: onSubmit),
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
        ],
      ],
    );
  }

  Widget _buildSummary(BuildContext context, AppLocalizations t) {
    final player = room.players.firstWhere(
      (p) => p.name == myName,
      orElse: () => Player(name: myName ?? '', joinedAt: DateTime.now()),
    );
    final s = player.submission;
    final symbol = room.config.currencySymbol;
    double? net;
    String status;
    if (s == null || s.markedAbsent) {
      status = t.playerStatusWaiting;
    } else {
      status = t.playerStatusSubmitted(s.buyInCount, s.remainingChips);
      final chipsIn = s.buyInCount * room.config.startingAmount;
      net = (s.remainingChips - chipsIn) / room.config.chipsPerUnit;
    }
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.hostCardTitle,
                  style: const TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
              const SizedBox(height: 4),
              Text(player.name, style: const TextStyle(fontWeight: FontWeight.w500)),
              Text(status, style: const TextStyle(fontSize: 12, color: Colors.white54)),
            ],
          ),
        ),
        if (net != null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(formatSigned(net, symbol),
                style: const TextStyle(fontFamily: 'Menlo')),
          ),
        TextButton(
          onPressed: onEdit,
          child: Text(t.buttonEdit),
        ),
      ],
    );
  }
}
