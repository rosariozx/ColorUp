import '../models/player.dart';
import '../models/room.dart';
import '../models/transfer.dart';

/// Per-player view data for the settlement result, derived once and shared by
/// the on-screen result list and the shareable image card.
class ResultCardData {
  final String name;
  final double netMoney;
  final int buyInCount;
  final List<Transfer> paying;
  final List<Transfer> receiving;

  const ResultCardData({
    required this.name,
    required this.netMoney,
    required this.buyInCount,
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
      buyInCount: p.submission!.buyInCount,
      paying: transfers.where((tx) => tx.from == p.name).toList(),
      receiving: transfers.where((tx) => tx.to == p.name).toList(),
    );
  }).toList()
    ..sort((a, b) => b.netMoney.compareTo(a.netMoney));
  return cards;
}

/// Top-line summary of a settled room for the Result header/banner/stats.
class ResultSummary {
  final ResultCardData? winner;
  final ResultCardData? biggestLoss;
  final String? mostBuyInsName;
  final int mostBuyIns;
  final int potChips;
  final double potMoney;
  final int playerCount;
  final int transferCount;
  final bool allSquare;

  const ResultSummary({
    required this.winner,
    required this.biggestLoss,
    required this.mostBuyInsName,
    required this.mostBuyIns,
    required this.potChips,
    required this.potMoney,
    required this.playerCount,
    required this.transferCount,
    required this.allSquare,
  });
}

ResultSummary resultSummary(Room room) {
  final List<ResultCardData> cards = buildResultCards(room);
  final List<Player> active = room.players
      .where((p) => p.submission != null && !p.submission!.markedAbsent)
      .toList();

  int potChips = 0;
  int mostBuyIns = 0;
  String? mostName;
  for (final Player p in active) {
    potChips += p.submission!.buyInCount * room.config.startingAmount;
    if (p.submission!.buyInCount > mostBuyIns) {
      mostBuyIns = p.submission!.buyInCount;
      mostName = p.name;
    }
  }

  final List<Transfer> transfers =
      room.settlement?.transfers ?? const <Transfer>[];
  final bool allSquare = transfers.isEmpty;

  return ResultSummary(
    winner: (cards.isNotEmpty && cards.first.netMoney > 0) ? cards.first : null,
    biggestLoss:
        (cards.isNotEmpty && cards.last.netMoney < 0) ? cards.last : null,
    mostBuyInsName: mostName,
    mostBuyIns: mostBuyIns,
    potChips: potChips,
    potMoney:
        room.config.chipsPerUnit == 0 ? 0 : potChips / room.config.chipsPerUnit,
    playerCount: active.length,
    transferCount: transfers.length,
    allSquare: allSquare,
  );
}
