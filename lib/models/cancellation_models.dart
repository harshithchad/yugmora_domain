enum ActorRole { rider, driver }

enum CancellationReason {
  // Rider reasons
  medicalEmergency,
  transitDisruption,
  scheduleChange,
  // Driver reasons
  vehicleBreakdown,
  severeTrafficBlock,
  personalConflict,
}

enum ProofStatus { none, pendingReview, verified, rejected }

enum CancellationTier {
  free12hPlus,      // >= 12 hours before pickup
  backup2To12h,     // 2 to <12 hours before pickup
  criticalUnder2h,  // < 2 hours or post-pickup
}

class ProofMetadata {
  final String sha256Hash;
  final DateTime submittedAt;
  final String source; // e.g., 'camera_capture', 'system_alert'
  final ProofStatus status;

  const ProofMetadata({
    required this.sha256Hash,
    required this.submittedAt,
    required this.source,
    this.status = ProofStatus.pendingReview,
  });
}