import 'dart:math';

enum CancelWindow { over12h, between2And12h, under2h }

class ScoreEvent {
  final String type; // completedOnTime, completedLate, cancel, noShow
  final String? cancelWindow; // over12h, between2And12h, under2h
  final DateTime timestamp;

  const ScoreEvent({
    required this.type,
    this.cancelWindow,
    required this.timestamp,
  });
}

class ScoreEngine {
  static const double r0 = 70.0;
  static const double k = 3.0;
  static const double halfLifeDays = 30.0;

  /// Determines which cancellation window applies before pickup.
  static CancelWindow getCancelWindow(DateTime scheduledTime, DateTime cancelTime) {
    final hoursBefore = scheduledTime.difference(cancelTime).inMinutes / 60.0;
    if (hoursBefore >= 12.0) return CancelWindow.over12h;
    if (hoursBefore >= 2.0) return CancelWindow.between2And12h;
    return CancelWindow.under2h;
  }

  /// Outcome value s_i scaled to 0..100 (formula uses 0..100 scale to match R0 = 70).
  static double? outcomeValue(String type, String? cancelWindow) {
    switch (type) {
      case 'completedOnTime':
        return 100.0; // 1.0
      case 'completedLate':
        return 70.0; // 0.7
      case 'cancel':
        if (cancelWindow == 'over12h') return 90.0; // 0.9
        if (cancelWindow == 'between2And12h') return 40.0; // 0.4
        return 10.0; // 0.1 (under2h)
      case 'noShow':
        return 0.0; // 0.0
      default:
        return null; // checkIn / runningLate don't directly score
    }
  }

  /// R = (sum(w_i * s_i) + k * R0) / (sum(w_i) + k), w_i = 0.5^(age_i / 30 days)
  static double calculateScore(List<ScoreEvent> events, {DateTime? now}) {
    final reference = now ?? DateTime.now().toUtc();
    double weightedSum = 0.0;
    double weightTotal = 0.0;

    for (final e in events) {
      final s = outcomeValue(e.type, e.cancelWindow);
      if (s == null) continue;
      final ageDays = max(0.0, reference.difference(e.timestamp).inMinutes / 1440.0);
      final w = pow(0.5, ageDays / halfLifeDays).toDouble();
      weightedSum += w * s;
      weightTotal += w;
    }

    final score = (weightedSum + k * r0) / (weightTotal + k);
    return double.parse(score.clamp(0.0, 100.0).toStringAsFixed(1));
  }

  static String badgeForScore(double score) {
    if (score >= 85.0) return 'Highly reliable';
    if (score >= 70.0) return 'Reliable';
    return 'Building';
  }
}