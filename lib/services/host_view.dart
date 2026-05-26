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
