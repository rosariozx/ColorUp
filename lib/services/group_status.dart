import '../models/room.dart';
import 'group_settings.dart';

/// What History shows next to a game.
enum GameMark { none, pending, hostedElsewhere, invalid }

/// Read-only snapshot of how settled games stand against the joined group.
/// One rule shared by History, the result screens and the Group screen.
class GroupStatus {
  final bool isJoined;
  final String? groupName;
  final DateTime? joinedAt;
  final Map<String, int> uploaded;
  final Map<String, GameState> states;

  GroupStatus._(this.isJoined, this.groupName, this.joinedAt, this.uploaded,
      this.states);

  factory GroupStatus.of(GroupSettings s) => GroupStatus._(
      s.isJoined, s.groupName, s.joinedAt, s.uploaded, s.states);

  /// What sync would do with [room]: explicit choice, else settled since join.
  bool isEligible(Room room) {
    if (!isJoined) return false;
    final bool? add = room.addToGroup;
    if (add != null) return add;
    final DateTime? at = room.settledAt;
    final DateTime? joined = joinedAt;
    if (at == null || joined == null) return false;
    return !at.isBefore(joined);
  }

  /// The game is on the server (at some revision).
  bool isUploaded(Room room) => uploaded.containsKey(room.id);

  GameMark markFor(Room room) {
    if (!isEligible(room)) return GameMark.none;
    final GameState? s = states[room.id];
    if (s != null && room.revision <= s.revision) {
      return s.state == 'invalid'
          ? GameMark.invalid
          : GameMark.hostedElsewhere;
    }
    if ((uploaded[room.id] ?? -1) < room.revision) return GameMark.pending;
    return GameMark.none;
  }
}
