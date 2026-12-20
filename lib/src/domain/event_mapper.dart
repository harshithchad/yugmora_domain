import 'score_engine.dart';

class RawTripEvent {
  final String type; // 'cancel' | 'runningLate' | 'checkIn' | 'noShow'
  final DateTime timestamp;
  final DateTime? scheduledPickup;
  final String? reason;

  const RawTripEvent({
    required this.type,
    required this.timestamp,
    this.scheduledPickup,
    this.reason,
  });
}

class EventMapper {
  static List<ScoredTripOutcome> toScoredOutcomes(List<RawTripEvent> events) {
    final sorted = [...events]..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final result = <ScoredTripOutcome>[];

    for (final e in sorted) {
      switch (e.type) {
        case 'checkIn':
          result.add(ScoredTripOutcome(
            outcome: TripOutcome.completedOnTime,
            occurredAt: e.timestamp,
            note: 'Checked in',
          ));
          break;
        case 'runningLate':
          result.add(ScoredTripOutcome(
            outcome: TripOutcome.completedLate,
            occurredAt: e.timestamp,
            note: e.reason ?? 'Late arrival',
          ));
          break;
        case 'noShow':
          result.add(ScoredTripOutcome(
            outcome: TripOutcome.noShow,
            occurredAt: e.timestamp,
            note: e.reason ?? 'Missed grace window',
          ));
          break;
        case 'cancel':
          final pickup = e.scheduledPickup ?? e.timestamp;
          final decision = ScoreEngine.classifyCancellation(
            scheduledPickup: pickup,
            cancelledAt: e.timestamp,
          );
          result.add(ScoredTripOutcome(
            outcome: decision.outcome,
            occurredAt: e.timestamp,
            note: e.reason ?? decision.reasonSummary,
          ));
          break;
      }
    }

    return result;
  }
}