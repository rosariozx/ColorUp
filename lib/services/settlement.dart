import '../models/room.dart';
import '../models/transfer.dart';

export '../models/transfer.dart' show Transfer;

const int conservationOverrideThreshold = 5;
const int minPlayersToSettle = 2;

sealed class SettlementResult {}

class SettlementOk extends SettlementResult {
  final List<Transfer> transfers;
  final int? adjustmentChips;
  SettlementOk(this.transfers, [this.adjustmentChips]);
}

class SettlementErrorConservation extends SettlementResult {
  final int delta;
  SettlementErrorConservation(this.delta);
}

class SettlementErrorNotEnoughPlayers extends SettlementResult {}

double _round2(double n) => (n * 100).round() / 100;

SettlementResult computeSettlement(Room room, {bool override = false}) {
  final active = room.players
      .where((p) => p.submission != null && !p.submission!.markedAbsent)
      .toList();

  if (active.length < minPlayersToSettle) {
    return SettlementErrorNotEnoughPlayers();
  }

  final cfg = room.config;
  final totalIn = active.fold<int>(
    0,
    (s, p) => s + p.submission!.buyInCount * cfg.startingAmount,
  );
  final totalOut = active.fold<int>(0, (s, p) => s + p.submission!.remainingChips);
  final delta = totalOut - totalIn;

  int? adjustmentChips;
  final remaining = {for (final p in active) p.name: p.submission!.remainingChips.toDouble()};

  if (delta != 0) {
    if (delta.abs() >= conservationOverrideThreshold || !override) {
      return SettlementErrorConservation(delta);
    }
    final perPlayer = delta / active.length;
    for (final p in active) {
      remaining[p.name] = p.submission!.remainingChips - perPlayer;
    }
    adjustmentChips = delta.abs();
  }

  final nets = active.map((p) {
    final chipsIn = p.submission!.buyInCount * cfg.startingAmount;
    final netChips = remaining[p.name]! - chipsIn;
    return _Net(p.name, _round2(netChips / cfg.chipsPerUnit));
  }).toList();

  final residual = _round2(nets.fold<double>(0, (s, n) => s + n.netMoney));
  if (residual != 0) {
    nets.sort((a, b) {
      final c = b.netMoney.abs().compareTo(a.netMoney.abs());
      return c != 0 ? c : a.name.compareTo(b.name);
    });
    nets[0] = _Net(nets[0].name, _round2(nets[0].netMoney - residual));
  }

  final transfers = _greedyTransfers(nets);
  return SettlementOk(transfers, adjustmentChips);
}

/// Settles one group of nets using the greedy largest-creditor ↔ largest-debtor
/// match. Returns the transfers; for an atomic zero-sum group of size m this is
/// exactly m-1 transfers. Deterministic (amount desc, then name asc).
List<Transfer> _greedyTransfers(List<_Net> groupNets) {
  final losers = groupNets
      .where((n) => n.netMoney < 0)
      .map((n) => _Balance(n.name, _round2(-n.netMoney)))
      .toList()
    ..sort((a, b) => b.amount.compareTo(a.amount) != 0
        ? b.amount.compareTo(a.amount)
        : a.name.compareTo(b.name));

  final winners = groupNets
      .where((n) => n.netMoney > 0)
      .map((n) => _Balance(n.name, n.netMoney))
      .toList()
    ..sort((a, b) => b.amount.compareTo(a.amount) != 0
        ? b.amount.compareTo(a.amount)
        : a.name.compareTo(b.name));

  final transfers = <Transfer>[];
  while (losers.isNotEmpty && winners.isNotEmpty) {
    final l = losers.first;
    final w = winners.first;
    final pay = _round2(l.amount < w.amount ? l.amount : w.amount);
    transfers.add(Transfer(from: l.name, to: w.name, amount: pay));
    losers[0] = _Balance(l.name, _round2(l.amount - pay));
    winners[0] = _Balance(w.name, _round2(w.amount - pay));
    if (losers.first.amount == 0) losers.removeAt(0);
    if (winners.isNotEmpty && winners.first.amount == 0) winners.removeAt(0);
  }
  return transfers;
}

class _Net {
  final String name;
  final double netMoney;
  const _Net(this.name, this.netMoney);
}

class _Balance {
  final String name;
  final double amount;
  const _Balance(this.name, this.amount);
}
