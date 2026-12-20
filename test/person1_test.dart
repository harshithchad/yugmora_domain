import 'package:test/test.dart';
import '../lib/src/domain/delay_predictor.dart';
import '../lib/src/domain/event_mapper.dart';
import '../lib/src/domain/score_engine.dart';

void main() {
  final now = DateTime(2026, 12, 19, 8, 0);

  group('ScoreEngine - outcomes & decay', () {
    test('Empty history returns prior score R0 = 70 (Reliable)', () {
      final res = ScoreEngine.calculateScore(outcomes: const [], now: now);
      expect(res.score, 70.0);
      expect(res.badge, ReliabilityBadge.reliable);
    });

    test('All 6 outcomes maintain expected ranking order', () {
      double scoreFor(TripOutcome o) => ScoreEngine.calculateScore(
            outcomes: [ScoredTripOutcome(outcome: o, occurredAt: now)],
            now: now,
          ).score;

      expect(scoreFor(TripOutcome.completedOnTime),
          greaterThan(scoreFor(TripOutcome.cancelled12hPlus)));
      expect(scoreFor(TripOutcome.cancelled12hPlus),
          greaterThan(scoreFor(TripOutcome.completedLate)));
      expect(scoreFor(TripOutcome.completedLate),
          greaterThan(scoreFor(TripOutcome.cancelled2To12h)));
      expect(scoreFor(TripOutcome.cancelled2To12h),
          greaterThan(scoreFor(TripOutcome.cancelledUnder2h)));
      expect(scoreFor(TripOutcome.cancelledUnder2h),
          greaterThan(scoreFor(TripOutcome.noShow)));
    });
  });

  group('ScoreEngine - cancellation windows', () {
    final pickup = DateTime(2026, 12, 19, 8, 0);

    test('12h+ before pickup is free cancel', () {
      final d = ScoreEngine.classifyCancellation(
        scheduledPickup: pickup,
        cancelledAt: pickup.subtract(const Duration(hours: 13)),
      );
      expect(d.window, CancelWindow.free12hPlus);
      expect(d.lateCompensationFlag, isFalse);
      expect(d.triggerBackupImmediately, isFalse);
    });

    test('2-12h before pickup is moderate hit and triggers backup', () {
      final d = ScoreEngine.classifyCancellation(
        scheduledPickup: pickup,
        cancelledAt: pickup.subtract(const Duration(hours: 5)),
      );
      expect(d.window, CancelWindow.moderate2To12h);
      expect(d.lateCompensationFlag, isFalse);
      expect(d.triggerBackupImmediately, isTrue);
    });

    test('Under 2h sets compensation flag', () {
      final d = ScoreEngine.classifyCancellation(
        scheduledPickup: pickup,
        cancelledAt: DateTime(2026, 12, 19, 7, 10),
      );
      expect(d.window, CancelWindow.lateUnder2h);
      expect(d.lateCompensationFlag, isTrue);
      expect(d.triggerBackupImmediately, isTrue);
    });
  });

  group('DelayPredictor', () {
    final monday8am = DateTime(2026, 12, 21, 8, 0);

    test('Falls back to 5 min when history is sparse', () {
      final f = DelayPredictor.forecast(
        originZone: 'Gate 2',
        destinationZone: 'Metro A',
        scheduledPickup: monday8am,
        history: const [],
      );
      expect(f.usedFallback, isTrue);
      expect(f.adaptiveGraceMinutes, 5);
    });

    test('Adjusts grace window upward on delayed corridor', () {
      final history = [
        const HistoricalDelaySample(
          originZone: 'Gate 2',
          destinationZone: 'Metro A',
          hourOfDay: 8,
          dayOfWeek: 1,
          delayMinutes: 8,
        ),
        const HistoricalDelaySample(
          originZone: 'Gate 2',
          destinationZone: 'Metro A',
          hourOfDay: 8,
          dayOfWeek: 1,
          delayMinutes: 7,
        ),
        const HistoricalDelaySample(
          originZone: 'Gate 2',
          destinationZone: 'Metro A',
          hourOfDay: 8,
          dayOfWeek: 1,
          delayMinutes: 9,
        ),
      ];

      final f = DelayPredictor.forecast(
        originZone: 'Gate 2',
        destinationZone: 'Metro A',
        scheduledPickup: monday8am,
        history: history,
      );
      expect(f.usedFallback, isFalse);
      expect(f.adaptiveGraceMinutes, 8);
      expect(f.riskLevel, DelayRiskLevel.high);
    });
  });

  group('EventMapper', () {
    test('Maps raw trip events in chronological order', () {
      final pickup = DateTime(2026, 12, 19, 8, 0);
      final mapped = EventMapper.toScoredOutcomes([
        RawTripEvent(
          type: 'cancel',
          timestamp: DateTime(2026, 12, 19, 7, 10),
          scheduledPickup: pickup,
          reason: 'Traffic',
        ),
        RawTripEvent(
          type: 'checkIn',
          timestamp: DateTime(2026, 12, 18, 8, 0),
        ),
      ]);

      expect(mapped.length, 2);
      expect(mapped.first.outcome, TripOutcome.completedOnTime);
      expect(mapped.last.outcome, TripOutcome.cancelledUnder2h);
    });
    group('Edge cases & boundaries', () {
    final pickup = DateTime(2026, 12, 19, 8, 0);

    test('Exact 12h and 2h cancellation boundaries', () {
      final at12h = ScoreEngine.classifyCancellation(
        scheduledPickup: pickup,
        cancelledAt: pickup.subtract(const Duration(hours: 12)),
      );
      expect(at12h.window, CancelWindow.free12hPlus);
      expect(at12h.triggerBackupImmediately, isFalse);

      final at2h = ScoreEngine.classifyCancellation(
        scheduledPickup: pickup,
        cancelledAt: pickup.subtract(const Duration(hours: 2)),
      );
      expect(at2h.window, CancelWindow.moderate2To12h);
      expect(at2h.lateCompensationFlag, isFalse);
      expect(at2h.triggerBackupImmediately, isTrue);
    });

    test('Cancellation after pickup still classifies as under 2h', () {
      final afterPickup = ScoreEngine.classifyCancellation(
        scheduledPickup: pickup,
        cancelledAt: pickup.add(const Duration(minutes: 15)),
      );
      expect(afterPickup.window, CancelWindow.lateUnder2h);
      expect(afterPickup.lateCompensationFlag, isTrue);
    });

    test('30-day half-life decays old no-show toward prior 70.0', () {
      final now = DateTime(2026, 12, 19, 8, 0);
      final freshNoShow = ScoreEngine.calculateScore(
        outcomes: [ScoredTripOutcome(outcome: TripOutcome.noShow, occurredAt: now)],
        now: now,
      );
      final oldNoShow = ScoreEngine.calculateScore(
        outcomes: [
          ScoredTripOutcome(
            outcome: TripOutcome.noShow,
            occurredAt: now.subtract(const Duration(days: 30)),
          ),
        ],
        now: now,
      );

      expect(oldNoShow.score, greaterThan(freshNoShow.score));
      expect(oldNoShow.score, 60.0);
    });

    test('Score clamping stays within 0.0..100.0', () {
      final now = DateTime(2026, 12, 19, 8, 0);
      final manyOnTime = List.generate(
        50,
        (i) => ScoredTripOutcome(
          outcome: TripOutcome.completedOnTime,
          occurredAt: now.subtract(Duration(minutes: i)),
        ),
      );
      final res = ScoreEngine.calculateScore(outcomes: manyOnTime, now: now);
      expect(res.score, lessThanOrEqualTo(100.0));
      expect(res.score, greaterThanOrEqualTo(0.0));
      expect(res.badge, ReliabilityBadge.highlyReliable);
    });

    test('DelayPredictor clamps grace window at 15 min and handles medium risk', () {
      final monday8am = DateTime(2026, 12, 21, 8, 0);

      final mediumHistory = List.generate(
        4,
        (_) => const HistoricalDelaySample(
          originZone: 'Gate 2',
          destinationZone: 'Metro A',
          hourOfDay: 8,
          dayOfWeek: 1,
          delayMinutes: 4,
        ),
      );
      final med = DelayPredictor.forecast(
        originZone: 'Gate 2',
        destinationZone: 'Metro A',
        scheduledPickup: monday8am,
        history: mediumHistory,
      );
      expect(med.riskLevel, DelayRiskLevel.medium);
      expect(med.adaptiveGraceMinutes, 5);

      final extremeHistory = List.generate(
        3,
        (_) => const HistoricalDelaySample(
          originZone: 'Gate 2',
          destinationZone: 'Metro A',
          hourOfDay: 8,
          dayOfWeek: 1,
          delayMinutes: 30,
        ),
      );
      final high = DelayPredictor.forecast(
        originZone: 'Gate 2',
        destinationZone: 'Metro A',
        scheduledPickup: monday8am,
        history: extremeHistory,
      );
      expect(high.adaptiveGraceMinutes, 15);
      expect(high.riskLevel, DelayRiskLevel.high);
    });

    test('EventMapper handles unknown event types and null scheduledPickup', () {
      final t = DateTime(2026, 12, 19, 8, 0);
      final mapped = EventMapper.toScoredOutcomes([
        RawTripEvent(type: 'unknown', timestamp: t),
        RawTripEvent(type: 'cancel', timestamp: t),
      ]);
      expect(mapped.length, 1);
      expect(mapped.first.outcome, TripOutcome.cancelledUnder2h);
    });
  });
  });
}