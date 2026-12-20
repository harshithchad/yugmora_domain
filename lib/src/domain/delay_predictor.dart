import 'dart:math' as math;

enum DelayRiskLevel { low, medium, high }

class HistoricalDelaySample {
  final String originZone;
  final String destinationZone;
  final int hourOfDay; // 0..23
  final int dayOfWeek; // 1 (Mon) .. 7 (Sun)
  final int delayMinutes; // >= 0

  const HistoricalDelaySample({
    required this.originZone,
    required this.destinationZone,
    required this.hourOfDay,
    required this.dayOfWeek,
    required this.delayMinutes,
  });
}

class DelayForecast {
  final int adaptiveGraceMinutes; // 5..15
  final DelayRiskLevel riskLevel;
  final int delayProbabilityPercent; // 0..100
  final String tip;
  final bool usedFallback;

  const DelayForecast({
    required this.adaptiveGraceMinutes,
    required this.riskLevel,
    required this.delayProbabilityPercent,
    required this.tip,
    required this.usedFallback,
  });
}

class DelayPredictor {
  static const int baseGraceMinutes = 5;
  static const int maxGraceMinutes = 15;
  static const int minSamplesRequired = 3;

  static DelayForecast forecast({
    required String originZone,
    required String destinationZone,
    required DateTime scheduledPickup,
    required List<HistoricalDelaySample> history,
  }) {
    final matching = history.where((s) {
      return s.originZone.trim().toLowerCase() == originZone.trim().toLowerCase() &&
          s.destinationZone.trim().toLowerCase() ==
              destinationZone.trim().toLowerCase() &&
          s.dayOfWeek == scheduledPickup.weekday &&
          (s.hourOfDay - scheduledPickup.hour).abs() <= 1;
    }).toList();

    if (matching.length < minSamplesRequired) {
      return const DelayForecast(
        adaptiveGraceMinutes: baseGraceMinutes,
        riskLevel: DelayRiskLevel.low,
        delayProbabilityPercent: 10,
        tip: 'Limited corridor history. Using standard 5-min grace window.',
        usedFallback: true,
      );
    }

    final avgDelay = matching
            .map((e) => math.max(0, e.delayMinutes))
            .reduce((a, b) => a + b) /
        matching.length;

    final lateCount = matching.where((e) => e.delayMinutes >= 5).length;
    final prob = ((lateCount / matching.length) * 100).round().clamp(0, 100);

    final adaptiveGrace = math
        .max(baseGraceMinutes, avgDelay.ceil())
        .clamp(baseGraceMinutes, maxGraceMinutes);

    final DelayRiskLevel level;
    final String tip;

    if (prob >= 50 || avgDelay >= 6.0) {
      level = DelayRiskLevel.high;
      tip =
          'High delay pattern ($originZone -> $destinationZone). Suggest leaving $adaptiveGrace min early or pre-arming backup.';
    } else if (prob >= 25 || avgDelay >= 3.0) {
      level = DelayRiskLevel.medium;
      tip = 'Moderate rush-hour delay. Grace window adjusted to $adaptiveGrace min.';
    } else {
      level = DelayRiskLevel.low;
      tip = 'Corridor usually on time. Standard $adaptiveGrace min grace window.';
    }

    return DelayForecast(
      adaptiveGraceMinutes: adaptiveGrace,
      riskLevel: level,
      delayProbabilityPercent: prob,
      tip: tip,
      usedFallback: false,
    );
  }
}