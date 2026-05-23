import '../models/room.dart';
import '../models/transfer.dart';

/// Per-player view data for the settlement result, derived once and shared by
/// the on-screen result list and the shareable image card.
class ResultCardData {
  final String name;
  final double netMoney;
  final List<Transfer> paying;
  final List<Transfer> receiving;

  const ResultCardData({
    required this.name,
    required this.netMoney,
    required this.paying,
    required this.receiving,
  });
}

/// Builds the per-player result rows for a settled [room]: filters to active
/// submitters, computes each net (in money units, rounded to 2 decimals),
/// partitions the settlement transfers into amounts paid vs received, and
/// sorts by net descending. Returns an empty list if there is no settlement.
List<ResultCardData> buildResultCards(Room room) {
  final transfers = room.settlement?.transfers ?? const <Transfer>[];
  final active = room.players
      .where((p) => p.submission != null && !p.submission!.markedAbsent)
      .toList();
  final cards = active.map((p) {
    final chipsIn = p.submission!.buyInCount * room.config.startingAmount;
    final net =
        ((p.submission!.remainingChips - chipsIn) / room.config.chipsPerUnit * 100)
                .round() /
            100;
    return ResultCardData(
      name: p.name,
      netMoney: net,
      paying: transfers.where((tx) => tx.from == p.name).toList(),
      receiving: transfers.where((tx) => tx.to == p.name).toList(),
    );
  }).toList()
    ..sort((a, b) => b.netMoney.compareTo(a.netMoney));
  return cards;
}
