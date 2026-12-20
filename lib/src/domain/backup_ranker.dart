enum BackupTier { hotStandby, windowFlexible, groupFallback }

class BackupCandidate {
  final String userId;
  final BackupTier tier;
  final double reliabilityScore; // 0..100
  final double detourFit;        // 0..1 (1 = zero detour)
  final double scheduleFit;      // 0..1 (1 = exact time match)
  final double acceptRate;       // 0..1 (historical accept rate)

  const BackupCandidate({
    required this.userId,
    required this.tier,
    required this.reliabilityScore,
    required this.detourFit,
    required this.scheduleFit,
    required this.acceptRate,
  });

  double get rankScore =>
      (0.45 * (reliabilityScore / 100.0)) +
      (0.30 * detourFit) +
      (0.15 * scheduleFit) +
      (0.10 * acceptRate);
}

class BackupRanker {
  static List<BackupCandidate> rank(List<BackupCandidate> candidates) {
    final sorted = List<BackupCandidate>.from(candidates);
    sorted.sort((a, b) {
      final tierCmp = a.tier.index.compareTo(b.tier.index);
      if (tierCmp != 0) return tierCmp;
      final scoreCmp = b.rankScore.compareTo(a.rankScore);
      if (scoreCmp != 0) return scoreCmp;
      return a.userId.compareTo(b.userId);
    });
    return sorted;
  }
}