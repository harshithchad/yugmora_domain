import 'package:serverpod/serverpod.dart';
import '../generated/protocol.dart';
import '../services/score_engine.dart';
import '../services/backup_matcher.dart';
import 'crew_endpoint.dart';

class TripEndpoint extends Endpoint {
  static const int offerTtlSeconds = 105; // 90-120s TTL window

  /// Cancels a trip, logs TripEvent, updates score, and dispatches Tier 1 backup.
  Future<TripInstance> cancel(
    Session session,
    int tripId,
    int userId,
    String reason, {
    String initiator = 'driver',
  }) async {
    final trip = await TripInstance.db.findById(session, tripId);
    if (trip == null) throw Exception('Trip $tripId not found');

    final now = DateTime.now().toUtc();
    final window = ScoreEngine.getCancelWindow(trip.scheduledTime, now);

    trip.status = 'cancelled';
    trip.seatStatus = 'OPEN';
    trip.initiator = initiator;
    if (window == CancelWindow.under2h) {
      trip.lateCompensationFlag = true;
    }
    await TripInstance.db.updateRow(session, trip);

    await TripEvent.db.insertRow(
      session,
      TripEvent(
        tripId: tripId,
        userId: userId,
        type: 'cancel',
        cancelWindow: window.name,
        timestamp: now,
        reason: reason,
      ),
    );

    await _recalculateUserScore(session, userId);

    // Auto-dispatch Tier 1 PENDING_OFFER for < 12h drops
    if (window != CancelWindow.over12h) {
      await dispatchNextTierOffer(session, tripId, tier: 1);
    }

    return trip;
  }

  /// Driver removes a passenger: marks seat OPEN, tags initiator: 'driver', triggers Tier 1 backup.
  Future> removePassenger(
    Session session,
    int tripId,
    int driverId,
    int riderId,
    String reason,
  ) async {
    final trip = await TripInstance.db.findById(session, tripId);
    if (trip == null) throw Exception('Trip $tripId not found');

    trip.seatStatus = 'OPEN';
    trip.initiator = 'driver';
    await TripInstance.db.updateRow(session, trip);

    await TripEvent.db.insertRow(
      session,
      TripEvent(
        tripId: tripId,
        userId: driverId,
        type: 'removePassenger',
        timestamp: DateTime.now().toUtc(),
        reason: 'initiator:driver | removedRider:$riderId | $reason',
      ),
    );

    final dispatchResult = await dispatchNextTierOffer(session, tripId, tier: 1);
    return {
      'tripId': '$tripId',
      'seatStatus': trip.seatStatus,
      'initiator': trip.initiator ?? 'driver',
      'dispatch': dispatchResult,
    };
  }

  /// Atomic PENDING_OFFER dispatcher with 105s TTL and Tier 1 -> Tier 2 -> Tier 3 fallback.
  Future<String> dispatchNextTierOffer(
    Session session,
    int tripId, {
    required int tier,
    int? crewId,
  }) async {
    // Tier 3: Group fallback (crew rotation or split cab)
    if (tier >= 3) {
      final trip = await TripInstance.db.findById(session, tripId);
      final pairing = trip == null ? null : await Pairing.db.findById(session, trip.pairingId);
      final targetCrewId = crewId ?? 1;
      final fallbackMsg = await CrewEndpoint().handleDriverDrop(
        session,
        targetCrewId,
        pairing?.driverId ?? 0,
      );
      return 'TIER_3_FALLBACK: $fallbackMsg';
    }

    return await session.db.transaction((transaction) async {
      final trip = await TripInstance.db.findById(session, tripId, transaction: transaction);
      if (trip == null) throw Exception('Trip $tripId not found');

      final pairing = await Pairing.db.findById(session, trip.pairingId, transaction: transaction);
      if (pairing == null) throw Exception('Pairing not found');

      final template = await CommuteTemplate.db.findById(
        session,
        pairing.templateId,
        transaction: transaction,
      );
      if (template == null) throw Exception('Template not found');

      // Exclude driver, riders, and anyone already offered for this trip
      final existingOffers = await BackupOffer.db.find(
        session,
        where: (t) => t.tripId.equals(tripId),
        transaction: transaction,
      );
      final exclude = <int>{
        pairing.driverId,
        ...pairing.riderIds,
        ...existingOffers.map((o) => o.candidateUserId),
      };

      final allTemplates = await CommuteTemplate.db.find(session, transaction: transaction);
      final allUsers = await AppUser.db.find(session, transaction: transaction);
      final userMap = {for (final u in allUsers) u.id!: u};

      final candidates = <BackupCandidate>[];
      for (final t in allTemplates) {
        final u = userMap[t.userId];
        if (u == null) continue;
        candidates.add(BackupCandidate(
          userId: t.userId,
          originZone: t.originZone,
          destinationZone: t.destinationZone,
          windowStart: t.windowStart,
          reliabilityScore: u.reliabilityScore,
        ));
      }

      final ranked = BackupMatcher.rankTopCandidates(
        candidates: candidates,
        originZone: template.originZone,
        destinationZone: template.destinationZone,
        windowStart: template.windowStart,
        excludeUserIds: exclude,
        limit: 1,
      );

      // No candidate left at this tier -> roll over to next tier
      if (ranked.isEmpty) {
        return 'NO_CANDIDATE_TIER_$tier';
      }

      final now = DateTime.now().toUtc();
      final offer = await BackupOffer.db.insertRow(
        session,
        BackupOffer(
          tripId: tripId,
          candidateUserId: ranked.first,
          tier: tier,
          status: 'PENDING_OFFER',
          expiresAt: now.add(const Duration(seconds: offerTtlSeconds)),
        ),
        transaction: transaction,
      );

      return 'DISPATCHED_TIER_${tier}_OFFER_${offer.id}_USER_${offer.candidateUserId}';
    });
  }

  /// Transactional accept/decline with TTL check and automatic Tier 1 -> Tier 2 -> Tier 3 rollover.
  Future> respondBackupOffer(
    Session session,
    int offerId,
    bool accept,
  ) async {
    int? rolloverTripId;
    int? nextTier;

    final result = await session.db.transaction((transaction) async {
      final offer = await BackupOffer.db.findById(session, offerId, transaction: transaction);
      if (offer == null) throw Exception('Offer $offerId not found');

      if (offer.status != 'PENDING_OFFER') {
        return {
          'offerId': '$offerId',
          'status': offer.status,
          'message': 'Offer already finalized as ${offer.status}.',
        };
      }

      final now = DateTime.now().toUtc();
      // TTL expired -> mark EXPIRED and trigger rollover
      if (now.isAfter(offer.expiresAt)) {
        offer.status = 'EXPIRED';
        await BackupOffer.db.updateRow(session, offer, transaction: transaction);
        rolloverTripId = offer.tripId;
        nextTier = offer.tier + 1;
        return {
          'offerId': '$offerId',
          'status': 'EXPIRED',
          'message': 'Offer TTL expired. Rolling over to Tier ${offer.tier + 1}.',
        };
      }

      if (accept) {
        offer.status = 'ACCEPTED';
        await BackupOffer.db.updateRow(session, offer, transaction: transaction);

        // Expire any other pending offers on this trip
        final others = await BackupOffer.db.find(
          session,
          where: (t) => t.tripId.equals(offer.tripId) & t.id.notEquals(offerId),
          transaction: transaction,
        );
        for (final o in others) {
          if (o.status == 'PENDING_OFFER') {
            o.status = 'EXPIRED';
            await BackupOffer.db.updateRow(session, o, transaction: transaction);
          }
        }

        // Mark seat back to FILLED
        final trip = await TripInstance.db.findById(session, offer.tripId, transaction: transaction);
        if (trip != null) {
          trip.seatStatus = 'FILLED';
          trip.status = 'planned';
          await TripInstance.db.updateRow(session, trip, transaction: transaction);
        }

        return {
          'offerId': '$offerId',
          'status': 'ACCEPTED',
          'message': 'Backup confirmed! Seat is now FILLED.',
        };
      } else {
        offer.status = 'DECLINED';
        await BackupOffer.db.updateRow(session, offer, transaction: transaction);
        rolloverTripId = offer.tripId;
        nextTier = offer.tier + 1;
        return {
          'offerId': '$offerId',
          'status': 'DECLINED',
          'message': 'Offer declined. Rolling over to Tier ${offer.tier + 1}.',
        };
      }
    });

    // Execute rollover outside the first transaction
    if (rolloverTripId != null && nextTier != null) {
      var rolloverStatus = await dispatchNextTierOffer(
        session,
        rolloverTripId!,
        tier: nextTier!,
      );
      // If Tier 2 had no candidate, cascade immediately into Tier 3 group fallback
      if (rolloverStatus.startsWith('NO_CANDIDATE_') && nextTier! < 3) {
        rolloverStatus = await dispatchNextTierOffer(
          session,
          rolloverTripId!,
          tier: 3,
        );
      }
      result['rollover'] = rolloverStatus;
    }

    return result;
  }

  Future<TripEvent> checkIn(Session session, int tripId, int userId) async {
    return await TripEvent.db.insertRow(
      session,
      TripEvent(
        tripId: tripId,
        userId: userId,
        type: 'checkIn',
        timestamp: DateTime.now().toUtc(),
      ),
    );
  }

  Future<TripInstance> runningLate(Session session, int tripId, int userId) async {
    final trip = await TripInstance.db.findById(session, tripId);
    if (trip == null) throw Exception('Trip $tripId not found');
    if (trip.lateExtensionUsed) {
      throw Exception('10-minute grace extension already used.');
    }

    trip.lateExtensionUsed = true;
    trip.scheduledTime = trip.scheduledTime.add(const Duration(minutes: 10));
    await TripInstance.db.updateRow(session, trip);

    await TripEvent.db.insertRow(
      session,
      TripEvent(
        tripId: tripId,
        userId: userId,
        type: 'runningLate',
        timestamp: DateTime.now().toUtc(),
      ),
    );
    return trip;
  }

  Future<TripInstance> markNoShow(Session session, int tripId, int userId) async {
    final trip = await TripInstance.db.findById(session, tripId);
    if (trip == null) throw Exception('Trip $tripId not found');

    trip.status = 'noShow';
    await TripInstance.db.updateRow(session, trip);

    await TripEvent.db.insertRow(
      session,
      TripEvent(
        tripId: tripId,
        userId: userId,
        type: 'noShow',
        timestamp: DateTime.now().toUtc(),
      ),
    );

    await _recalculateUserScore(session, userId);
    return trip;
  }

  Future<void> _recalculateUserScore(Session session, int userId) async {
    final user = await AppUser.db.findById(session, userId);
    if (user == null) return;

    final events = await TripEvent.db.find(
      session,
      where: (t) => t.userId.equals(userId),
    );

    final scoreEvents = events
        .map((e) => ScoreEvent(
              type: e.type,
              cancelWindow: e.cancelWindow,
              timestamp: e.timestamp,
            ))
        .toList();

    user.reliabilityScore = ScoreEngine.calculateScore(scoreEvents);
    await AppUser.db.updateRow(session, user);
  }
}