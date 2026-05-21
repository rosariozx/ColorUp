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

  Map<String, dynamic> toJson() => {
        'buyInCount': buyInCount,
        'remainingChips': remainingChips,
        'submittedAt': submittedAt.toIso8601String(),
        'markedAbsent': markedAbsent,
      };
}

class Player {
  final String name;
  final DateTime joinedAt;
  PlayerSubmission? submission;

  Player({required this.name, required this.joinedAt, this.submission});

  Map<String, dynamic> toJson() => {
        'name': name,
        'joinedAt': joinedAt.toIso8601String(),
        if (submission != null) 'submission': submission!.toJson(),
      };
}
