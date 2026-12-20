import '../../models/cancellation_models.dart';

class CancellationDecision {
  final CancellationTier tier;
  final bool triggerBackup;
  final bool compensationFlag;
  final bool provisionalHold;
  final bool penalizeTarget; // false if driver removed a passenger

  const CancellationDecision({
    required this.tier,
    required this.triggerBackup,
    required this.compensationFlag,
    required this.provisionalHold,
    required this.penalizeTarget,
  });
}

class CancellationPolicyEvaluator {
  static CancellationDecision evaluate({
    required Duration leadTime,
    required ActorRole initiator,
    required ActorRole target,
    required CancellationReason reason,
    ProofMetadata? proof,
    bool highCorridorDelay = false,
  }) {
    final hours = leadTime.inMinutes / 60.0;
    final tier = hours >= 12.0
        ? CancellationTier.free12hPlus
        : hours >= 2.0
            ? CancellationTier.backup2To12h
            : CancellationTier.criticalUnder2h;

    final isDriverRemovingRider =
        initiator == ActorRole.driver && target == ActorRole.rider;

    final isTrafficReason = reason == CancellationReason.transitDisruption ||
        reason == CancellationReason.severeTrafficBlock;

    final provisionalHold =
        (proof != null && proof.status == ProofStatus.pendingReview) ||
            (highCorridorDelay && isTrafficReason) ||
            reason == CancellationReason.medicalEmergency;

    final triggerBackup =
        tier != CancellationTier.free12hPlus || isDriverRemovingRider;
    final compensationFlag =
        tier == CancellationTier.criticalUnder2h && !provisionalHold;

    return CancellationDecision(
      tier: tier,
      triggerBackup: triggerBackup,
      compensationFlag: compensationFlag,
      provisionalHold: provisionalHold,
      penalizeTarget: !isDriverRemovingRider,
    );
  }
}