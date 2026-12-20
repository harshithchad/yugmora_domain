import 'package:test/test.dart';
import 'package:yugmora_domain/models/cancellation_models.dart';
import 'package:yugmora_domain/src/domain/cancellation_policy.dart';
import 'package:yugmora_domain/src/domain/backup_ranker.dart';

void main() {
  test('12h+ cancel is free and does not trigger backup', () {
    final res = CancellationPolicyEvaluator.evaluate(
      leadTime: const Duration(hours: 14),
      initiator: ActorRole.rider,
      target: ActorRole.rider,
      reason: CancellationReason.scheduleChange,
    );
    expect(res.tier, CancellationTier.free12hPlus);
    expect(res.triggerBackup, isFalse);
    expect(res.compensationFlag, isFalse);
  });

  test('Driver removing passenger triggers backup without penalizing rider', () {
    final res = CancellationPolicyEvaluator.evaluate(
      leadTime: const Duration(hours: 1),
      initiator: ActorRole.driver,
      target: ActorRole.rider,
      reason: CancellationReason.severeTrafficBlock,
      highCorridorDelay: true,
    );
    expect(res.triggerBackup, isTrue);
    expect(res.penalizeTarget, isFalse);
    expect(res.provisionalHold, isTrue);
  });

  test('BackupRanker prioritizes Tier 1 over Tier 2 and ranks by weighted score', () {
    final ranked = BackupRanker.rank([
      const BackupCandidate(
        userId: 't2_high',
        tier: BackupTier.windowFlexible,
        reliabilityScore: 99,
        detourFit: 1,
        scheduleFit: 1,
        acceptRate: 1,
      ),
      const BackupCandidate(
        userId: 't1_low',
        tier: BackupTier.hotStandby,
        reliabilityScore: 60,
        detourFit: 0.5,
        scheduleFit: 0.5,
        acceptRate: 0.5,
      ),
      const BackupCandidate(
        userId: 't1_high',
        tier: BackupTier.hotStandby,
        reliabilityScore: 90,
        detourFit: 0.9,
        scheduleFit: 0.8,
        acceptRate: 0.9,
      ),
    ]);
    expect(ranked.map((c) => c.userId).toList(), ['t1_high', 't1_low', 't2_high']);
  });
}