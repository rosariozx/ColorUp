import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../format.dart';
import '../models/room.dart';
import '../models/player.dart';
import '../providers/app_providers.dart';
import '../services/room_repository.dart';
import '../widgets/primary_button.dart';
import '../widgets/room_code_display.dart';

class HostScreen extends ConsumerStatefulWidget {
  const HostScreen({super.key});
  @override
  ConsumerState<HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends ConsumerState<HostScreen> {
  String? joinUrl;
  String? error;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    Future.microtask(_resolveJoinUrl);
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _resolveJoinUrl() async {
    final code = ref.read(hostSessionProvider).code;
    final port = ref.read(embeddedServerProvider).port;
    if (code == null || port == null) return;
    final ip = await ref.read(networkInfoProvider).getLanIp();
    if (ip == null) {
      setState(() => error = 'Connect to WiFi to host a room.');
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
        setState(() => error = e.message);
      }
    }
  }

  void _showOverridePrompt(int delta) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Off by $delta chips'),
        content: const Text('Usually means a small recount error. Override and proceed? (Only works if off by <5 chips.)'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _settle(override: true);
            },
            child: const Text('Override'),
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

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(currentRoomProvider);
    if (room == null) return const Scaffold(body: Center(child: Text('No active room')));

    final activeSubmissions = room.players.where((p) => p.submission != null && !p.submission!.markedAbsent).length;
    final canSettle = activeSubmissions >= 2;

    return Scaffold(
      appBar: AppBar(title: const Text('ColorUp')),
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
            Row(
              children: [
                Expanded(child: Text('Roster (${room.players.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500))),
                TextButton(onPressed: () => ref.read(hostSessionProvider.notifier).bump(), child: const Text('Refresh')),
              ],
            ),
            if (room.players.isEmpty)
              const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No players yet. Share the code.', style: TextStyle(color: Colors.white54)))
            else
              ...room.players.map((p) => _PlayerRow(player: p, room: room, onMarkAbsent: () => _markAbsent(p.name))),
            const SizedBox(height: 16),
            PrimaryButton(label: 'Settle', onPressed: canSettle ? _settle : null),
            const SizedBox(height: 4),
            Text(
              canSettle ? 'Verifies chip totals, then computes who pays whom.' : 'Waiting for ≥2 submissions.',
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
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: Colors.white12), borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('CONFIG', style: TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Text('${room.config.startingAmount} chips per buy-in · ${room.config.chipsPerUnit} chips = 1${room.config.currencySymbol.glyph}'),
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
    final s = player.submission;
    String status;
    double? net;
    if (s == null) {
      status = 'waiting on submission';
    } else if (s.markedAbsent) {
      status = 'marked absent';
    } else {
      status = '${s.buyInCount} buy-ins · ${s.remainingChips} chips';
      final chipsIn = s.buyInCount * room.config.startingAmount;
      net = (s.remainingChips - chipsIn) / room.config.chipsPerUnit;
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(8)),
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
            Text(formatSigned(net, room.config.currencySymbol), style: const TextStyle(fontFamily: 'Menlo')),
          if (s == null) ...[
            const SizedBox(width: 8),
            TextButton(onPressed: onMarkAbsent, child: const Text('Absent', style: TextStyle(fontSize: 12))),
          ],
        ],
      ),
    );
  }
}
