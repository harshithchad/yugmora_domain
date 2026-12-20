import 'dart:math' as math;

enum TripOutcome {
  completedOnTime(1.0, 'Completed on time'),
  completedLate(0.7, 'Completed late'),
  cancelled12hPlus(0.9, 'Cancelled 12h+ early'),
  cancelled2To12h(0.4, 'Cancelled 2-12h before pickup'),
  cancelledUnder2h(0.1, 'Cancelled under 2h before pickup'),
  noShow(0.0, 'No-show');

  final double weightValue;
  final String label;

  const TripOutcome(this.weightValue, this.label);
}

enum CancelWindow {
  free12hPlus,
  moderate2To12h,
  lateUnder2h,
}

enum ReliabilityBadge {
  building('Building'),
  reliable('Reliable'),
  highlyReliable('Highly reliable');

  final String label;
  const ReliabilityBadge(this.label);
}

class ScoredTripOutcome {
  final TripOutcome outcome;
  final DateTime occurredAt;
  final String? note;

  const ScoredTripOutcome({
    required this.outcome,
    required this.occurredAt,
    this.note,
  });
}

class CancellationDecision {
  final CancelWindow window;
  final TripOutcome outcome;
  final bool lateCompensationFlag;
  final bool triggerBackupImmediately;
  final String reasonSummary;

  const CancellationDecision({
    required this.window,
    required this.outcome,
    required this.lateCompensationFlag,
    required this.triggerBackupImmediately,
    required this.reasonSummary,
  });
}

class ScoreResult {
  final double score; // 0.0 to 100.0
  final ReliabilityBadge badge;
  final List<String> recentReasons;

  const ScoreResult({
    required this.score,
    required this.badge,
    required this.recentReasons,
  });
}

class ScoreEngine {
  static const double r0 = 70.0;
  static const double k = 3.0;
  static const double halfLifeDays = 30.0;

  /// R = (sum(w_i * s_i) + k * R0) / (sum(w_i) + k)
  /// with w_i = 0.5^(age_days / 30) and s_i scaled to 0..100.
  static ScoreResult calculateScore({
    required List<ScoredTripOutcome> outcomes,
    required DateTime now,
  }) {
    double weightedSum = 0.0;
    double totalWeight = 0.0;

    for (final entry in outcomes) {
      final minutesOld = math.max(0, now.difference(entry.occurredAt).inMinutes);
      final ageDays = minutesOld / (60.0 * 24.0);
      final weight = math.pow(0.5, ageDays / halfLifeDays).toDouble();
      final scoreValue = entry.outcome.weightValue * 100.0;

      weightedSum += weight * scoreValue;
      totalWeight += weight;
    }

    final rawScore = (weightedSum + (k * r0)) / (totalWeight + k);
    final clamped = rawScore.clamp(0.0, 100.0);

    final reasons = outcomes.reversed
        .take(5)
        .map((e) => (e.note == null || e.note!.isEmpty)
            ? e.outcome.label
            : '${e.outcome.label} (${e.note})')
        .toList();

    return ScoreResult(
      score: double.parse(clamped.toStringAsFixed(1)),
      badge: badgeForScore(clamped),
      recentReasons: reasons,
    );
  }

  static CancellationDecision classifyCancellation({
    required DateTime scheduledPickup,
    required DateTime cancelledAt,
  }) {
    final minutesBefore = scheduledPickup.difference(cancelledAt).inMinutes;

    if (minutesBefore >= 12 * 60) {
      return const CancellationDecision(
        window: CancelWindow.free12hPlus,
        outcome: TripOutcome.cancelled12hPlus,
        lateCompensationFlag: false,
        triggerBackupImmediately: false,
        reasonSummary: 'Free cancel (12h+ before pickup).',
      );
    }

    if (minutesBefore >= 2 * 60) {
      return const CancellationDecision(
        window: CancelWindow.moderate2To12h,
        outcome: TripOutcome.cancelled2To12h,
        lateCompensationFlag: false,
        triggerBackupImmediately: true,
        reasonSummary: 'Moderate hit (2-12h before). Backups offered.',
      );
    }

    return const CancellationDecision(
      window: CancelWindow.lateUnder2h,
      outcome: TripOutcome.cancelledUnder2h,
      lateCompensationFlag: true,
      triggerBackupImmediately: true,
      reasonSummary: 'Large hit (<2h before). Compensation flag set; backups paged.',
    );
  }

  static ReliabilityBadge badgeForScore(double score) {
    if (score >= 85.0) return ReliabilityBadge.highlyReliable;
    if (score >= 65.0) return ReliabilityBadge.reliable;
    return ReliabilityBadge.building;
  }
}