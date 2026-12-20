import 'package:serverpod/serverpod.dart';
import '../generated/protocol.dart';
import '../services/score_engine.dart';

class ReliabilityEndpoint extends Endpoint {
  /// Submits cancellation proof and places a provisional hold on the harsh penalty.
  Future<CancellationProof> submitCancellationProof(
    Session session,
    int tripId,
    int userId,
    String reasonCode,
    String proofHash,
    String? notes,
  ) async {
    final proof = await CancellationProof.db.insertRow(
      session,
      CancellationProof(
        tripId: tripId,
        userId: userId,
        reasonCode: reasonCode,
        proofHash: proofHash,
        notes: notes,
        status: 'PENDING_REVIEW',
        provisionalPenaltyHeld: true,
        submittedAt: DateTime.now().toUtc(),
      ),
    );

    // Recalculate excluding held cancel events so score reflects provisional hold
    await recalculateWithHolds(session, userId);
    return proof;
  }

  /// Approves or rejects proof, releases the provisional hold, and recalculates score.
  Future> resolveProof(
    Session session,
    int proofId,
    bool approved,
  ) async {
    final proof = await CancellationProof.db.findById(session, proofId);
    if (proof == null) throw Exception('Proof $proofId not found');

    proof.status = approved ? 'APPROVED' : 'REJECTED';
    proof.provisionalPenaltyHeld = false;
    await CancellationProof.db.updateRow(session, proof);

    // If approved, soften the cancel event to over12h (excused)
    if (approved) {
      final events = await TripEvent.db.find(
        session,
        where: (t) =>
            t.tripId.equals(proof.tripId) &
            t.userId.equals(proof.userId) &
            t.type.equals('cancel'),
      );
      for (final e in events) {
        e.cancelWindow = 'over12h';
        await TripEvent.db.updateRow(session, e);
      }
    }

    final newScore = await recalculateWithHolds(session, proof.userId);
    return {
      'proofId': '$proofId',
      'status': proof.status,
      'updatedScore': '$newScore',
      'badge': ScoreEngine.badgeForScore(newScore),
    };
  }

  /// Recalculates user score while holding out any cancel event with an active proof hold.
  Future<double> recalculateWithHolds(Session session, int userId) async {
    final user = await AppUser.db.findById(session, userId);
    if (user == null) throw Exception('User $userId not found');

    final heldProofs = await CancellationProof.db.find(
      session,
      where: (t) =>
          t.userId.equals(userId) & t.provisionalPenaltyHeld.equals(true),
    );
    final heldTripIds = heldProofs.map((p) => p.tripId).toSet();

    final events = await TripEvent.db.find(
      session,
      where: (t) => t.userId.equals(userId),
    );

    final scoreEvents = events
        .where((e) => !(e.type == 'cancel' && heldTripIds.contains(e.tripId)))
        .map((e) => ScoreEvent(
              type: e.type,
              cancelWindow: e.cancelWindow,
              timestamp: e.timestamp,
            ))
        .toList();

    final score = ScoreEngine.calculateScore(scoreEvents);
    user.reliabilityScore = score;
    await AppUser.db.updateRow(session, user);
    return score;
  }

  /// Returns current score, badge, and active provisional hold status for the UI.
  Future> getReliabilitySummary(
    Session session,
    int userId,
  ) async {
    final user = await AppUser.db.findById(session, userId);
    if (user == null) throw Exception('User $userId not found');

    final activeHolds = await CancellationProof.db.find(
      session,
      where: (t) =>
          t.userId.equals(userId) & t.provisionalPenaltyHeld.equals(true),
    );

    return {
      'userId': '$userId',
      'name': user.name,
      'score': '${user.reliabilityScore}',
      'badge': ScoreEngine.badgeForScore(user.reliabilityScore),
      'completedCount': '${user.completedCount}',
      'provisionalHoldActive': '${activeHolds.isNotEmpty}',
    };
  }
}