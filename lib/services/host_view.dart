import '../models/player.dart';
import '../models/room.dart';

/// Running chip tally for the Host screen's pre-settle reconciliation line.
class HostReconciliation {
  final int enteredChips;
  final int expectedChips;
  const HostReconciliation({required this.enteredChips, required this.expectedChips});

  int get deltaChips => enteredChips - expectedChips;
  bool get balanced => deltaChips == 0;
}

bool _isActive(Player p) => p.submission != null && !p.submission!.markedAbsent;

/// Chips on the table vs. chips bought in, over players who have submitted and
/// are not marked absent. `balanced` means the room will settle without an
/// off-by-N override.
HostReconciliation hostReconciliation(Room room) {
  int entered = 0;
  int expected = 0;
  for (final p in room.players) {
    if (!_isActive(p)) continue;
    entered += p.submission!.remainingChips;
    expected += p.submission!.buyInCount * room.config.startingAmount;
  }
  return HostReconciliation(enteredChips: entered, expectedChips: expected);
}

/// "$20" (whole) or "$22.50" (fractional) — the buy-in price implied by
/// startingAmount / chipsPerUnit, for the Host config pill.
String buyInPriceLabel(RoomConfig config) {
  final double price = config.startingAmount / config.chipsPerUnit;
  final bool whole = (price - price.roundToDouble()).abs() < 0.005;
  final String body = whole ? price.toStringAsFixed(0) : price.toStringAsFixed(2);
  return '${config.currencySymbol.glyph}$body';
}

/// Roster as shown on Host: players still waiting float to the top, then
/// submitted, then absent; ties keep join order. [hostName], when non-null,
/// omits that player (legacy host-own-card behavior — the host screen now
/// passes null so every player, host included, is listed).
List<Player> rosterForDisplay(Room room, {required String? hostName}) {
  int rank(Player p) {
    if (p.submission == null) return 0;
    if (p.submission!.markedAbsent) return 2;
    return 1;
  }

  final List<Player> list =
      room.players.where((p) => hostName == null || p.name != hostName).toList();
  list.sort((a, b) {
    final int byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) return byRank;
    return a.joinedAt.compareTo(b.joinedAt);
  });
  return list;
}

/// How many players have entered, out of those still expected to (active =
/// submitted-or-waiting, excluding absent; [hostName], when non-null, also
/// excludes that player — legacy, the host screen now passes null).
class SubmissionProgress {
  final int entered;
  final int active;
  const SubmissionProgress({required this.entered, required this.active});
}

SubmissionProgress submissionProgress(Room room, {required String? hostName}) {
  int entered = 0;
  int active = 0;
  for (final p in room.players) {
    if (hostName != null && p.name == hostName) continue;
    if (p.submission != null && p.submission!.markedAbsent) continue;
    active += 1;
    if (p.submission != null) entered += 1;
  }
  return SubmissionProgress(entered: entered, active: active);
}
