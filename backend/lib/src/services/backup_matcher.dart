class BackupCandidate {
  final int userId;
  final String originZone;
  final String destinationZone;
  final String windowStart;
  final double reliabilityScore;

  const BackupCandidate({
    required this.userId,
    required this.originZone,
    required this.destinationZone,
    required this.windowStart,
    required this.reliabilityScore,
  });
}

class BackupMatcher {
  /// Ranks candidates by same zones, time overlap, and reliability score.
  static List<int> rankTopCandidates({
    required List<BackupCandidate> candidates,
    required String originZone,
    required String destinationZone,
    required String windowStart,
    required Set<int> excludeUserIds,
    int limit = 2,
  }) {
    final scored = <(int, double)>[];

    for (final c in candidates) {
      if (excludeUserIds.contains(c.userId)) continue;
      double rankScore = c.reliabilityScore;
      if (c.originZone == originZone && c.destinationZone == destinationZone) {
        rankScore += 50.0;
      }
      if (c.windowStart == windowStart) {
        rankScore += 25.0;
      }
      scored.add((c.userId, rankScore));
    }

    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(limit).map((e) => e.$1).toList();
  }
}