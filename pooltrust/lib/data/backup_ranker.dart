class CommuterCandidate {
  final String id;
  final String name;
  final String originZone;
  final String destinationZone;
  final int startMinutes; // e.g., 08:30 = 8 * 60 + 30 = 510
  final int endMinutes; // e.g., 09:00 = 540
  final double reliabilityScore; // 0 to 100

  CommuterCandidate({
    required this.id,
    required this.name,
    required this.originZone,
    required this.destinationZone,
    required this.startMinutes,
    required this.endMinutes,
    required this.reliabilityScore,
  });
}

class RankedBackup {
  final CommuterCandidate candidate;
  final double matchScore;

  RankedBackup(this.candidate, this.matchScore);
}

List<RankedBackup> getTopTwoBackups({
  required CommuterCandidate cancelledTripDriver,
  required List<CommuterCandidate> availableCandidates,
}) {
  final ranked = <RankedBackup>[];

  for (final c in availableCandidates) {
    if (c.id == cancelledTripDriver.id) continue;

    // 1. Zone match (40%)
    double zoneMatch = 0.0;
    if (c.originZone == cancelledTripDriver.originZone &&
        c.destinationZone == cancelledTripDriver.destinationZone) {
      zoneMatch = 1.0;
    } else if (c.originZone == cancelledTripDriver.originZone ||
        c.destinationZone == cancelledTripDriver.destinationZone) {
      zoneMatch = 0.5;
    }

    // 2. Time overlap (35%)
    final overlapStart = cancelledTripDriver.startMinutes > c.startMinutes
        ? cancelledTripDriver.startMinutes
        : c.startMinutes;
    final overlapEnd = cancelledTripDriver.endMinutes < c.endMinutes
        ? cancelledTripDriver.endMinutes
        : c.endMinutes;
    final overlapMinutes = (overlapEnd - overlapStart).clamp(0, 9999);
    final tripDuration =
        (cancelledTripDriver.endMinutes - cancelledTripDriver.startMinutes)
            .clamp(1, 9999);
    final timeOverlap = (overlapMinutes / tripDuration).clamp(0.0, 1.0);

    // 3. Reliability score (25%)
    final scoreFactor = (c.reliabilityScore / 100.0).clamp(0.0, 1.0);

    final totalScore =
        (0.40 * zoneMatch) + (0.35 * timeOverlap) + (0.25 * scoreFactor);

    ranked.add(RankedBackup(c, totalScore));
  }

  ranked.sort((a, b) => b.matchScore.compareTo(a.matchScore));
  return ranked.take(2).toList();
}