import '../models/player.dart';
import '../models/room.dart';
import 'room_repository.dart';

/// A scratch copy of a settled game, opened for editing.
///
/// The copy lives in its own store-less [RoomRepository], so nothing the host
/// does while editing touches the saved game (or any active game) until the
/// edit is committed with [RoomRepository.replaceSettled].
class EditDraft {
  /// Deep copy of the game as it was when editing started.
  final Room original;

  /// Holds only the draft room; never persists.
  final RoomRepository repo;

  EditDraft._(this.original, this.repo);

  factory EditDraft.from(Room room) {
    final Room original = _copy(room);
    final Room draft = _copy(room);
    _reset(draft);
    return EditDraft._(original, RoomRepository()..hydrate(draft));
  }

  String get code => original.code;

  Room get room => repo.snapshot(code)!;

  /// True when the roster or anyone's numbers differ from [original].
  /// Submission timestamps are ignored, so re-saving the same numbers is not
  /// a change.
  bool get hasChanges {
    final List<Player> a = original.players;
    final List<Player> b = room.players;
    if (a.length != b.length) return true;
    final Map<String, Player> byName = <String, Player>{
      for (final Player p in a) p.name.toLowerCase(): p,
    };
    for (final Player p in b) {
      final Player? o = byName[p.name.toLowerCase()];
      if (o == null || o.name != p.name) return true;
      if (!_sameSubmission(o.submission, p.submission)) return true;
    }
    return false;
  }

  /// Returns the draft to open after a settle whose commit failed, so the
  /// host can retry Recalculate.
  void reopen() => _reset(room);

  static bool _sameSubmission(PlayerSubmission? x, PlayerSubmission? y) {
    if (x == null || y == null) return x == y;
    return x.buyInCount == y.buyInCount &&
        x.remainingChips == y.remainingChips &&
        x.markedAbsent == y.markedAbsent;
  }

  static Room _copy(Room room) => Room.fromJson(room.toJson());

  static void _reset(Room room) {
    room.status = RoomStatus.open;
    room.settlement = null;
    room.settledAt = null;
  }
}
