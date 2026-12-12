class PlayerSubmission {
  final int buyInCount;
  final int remainingChips;
  final DateTime submittedAt;
  final bool markedAbsent;

  const PlayerSubmission({
    required this.buyInCount,
    required this.remainingChips,
    required this.submittedAt,
    this.markedAbsent = false,
  });

  Map<String, Object?> toJson() => <String, Object?>{
        'buyInCount': buyInCount,
        'remainingChips': remainingChips,
        'submittedAt': submittedAt.toUtc().toIso8601String(),
        'markedAbsent': markedAbsent,
      };

  factory PlayerSubmission.fromJson(Map<String, Object?> j) => PlayerSubmission(
        buyInCount: j['buyInCount'] as int,
        remainingChips: j['remainingChips'] as int,
        submittedAt: DateTime.parse(j['submittedAt'] as String),
        markedAbsent: j['markedAbsent'] as bool? ?? false,
      );
}

class Player {
  final String name;
  final DateTime joinedAt;
  PlayerSubmission? submission;

  /// True when the player joined from a guest's browser rather than being
  /// typed in by the host.
  final bool joinedFromBrowser;

  /// Earlier names of a renamed browser player, so a guest still using one of
  /// them is recognised. Reserved: no other player may take them.
  final List<String> formerNames;

  Player({
    required this.name,
    required this.joinedAt,
    this.submission,
    this.joinedFromBrowser = false,
    List<String>? formerNames,
  }) : formerNames = List<String>.of(formerNames ?? const <String>[]);

  Map<String, Object?> toJson() => <String, Object?>{
        'name': name,
        'joinedAt': joinedAt.toUtc().toIso8601String(),
        'submission': submission?.toJson(),
        if (joinedFromBrowser) 'joinedFromBrowser': true,
        if (formerNames.isNotEmpty) 'formerNames': formerNames,
      };

  factory Player.fromJson(Map<String, Object?> j) {
    final player = Player(
      name: j['name'] as String,
      joinedAt: DateTime.parse(j['joinedAt'] as String),
      joinedFromBrowser: j['joinedFromBrowser'] as bool? ?? false,
      formerNames: (j['formerNames'] as List<Object?>?)?.cast<String>(),
    );
    final s = j['submission'];
    if (s != null) {
      player.submission =
          PlayerSubmission.fromJson(s as Map<String, Object?>);
    }
    return player;
  }
}
