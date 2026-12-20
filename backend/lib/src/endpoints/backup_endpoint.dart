import 'package:serverpod/serverpod.dart';
import '../generated/protocol.dart';
import '../services/backup_matcher.dart';

class BackupEndpoint extends Endpoint {
  static const int offerTtlSeconds = 105; // 90-120s TTL window

  /// Ranks and sends PENDING_OFFER rows (with 105s TTL) to the top 2 alternates.
  Future<List<BackupOffer>> offer(Session session, int tripId) async {
    final trip = await TripInstance.db.findById(session, tripId);
    if (trip == null) throw Exception('Trip $tripId not found');

    final pairing = await Pairing.db.findById(session, trip.pairingId);
    if (pairing == null) throw Exception('Pairing not found');

    final template = await CommuteTemplate.db.findById(session, pairing.templateId);
    if (template == null) throw Exception('Template not found');

    final allTemplates = await CommuteTemplate.db.find(session);
    final allUsers = await AppUser.db.find(session);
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

    final exclude = {pairing.driverId, ...pairing.riderIds};
    final topIds = BackupMatcher.rankTopCandidates(
      candidates: candidates,
      originZone: template.originZone,
      destinationZone: template.destinationZone,
      windowStart: template.windowStart,
      excludeUserIds: exclude,
      limit: 2,
    );

    final expiresAt = DateTime.now().toUtc().add(
      const Duration(seconds: offerTtlSeconds),
    );

    final created = <BackupOffer>[];
    for (int i = 0; i < topIds.length; i++) {
      final offerRow = await BackupOffer.db.insertRow(
        session,
        BackupOffer(
          tripId: tripId,
          candidateUserId: topIds[i],
          tier: i + 1,
          status: 'PENDING_OFFER',
          expiresAt: expiresAt,
        ),
      );
      created.add(offerRow);
    }
    return created;
  }

  /// Transactional first-to-accept wins; checks TTL and expires all other offers.
  Future<BackupOffer> accept(Session session, int offerId) async {
    return await session.db.transaction((transaction) async {
      final offer = await BackupOffer.db.findById(
        session,
        offerId,
        transaction: transaction,
      );
      if (offer == null) throw Exception('Offer $offerId not found');

      if (offer.status != 'PENDING_OFFER') {
        throw Exception('Offer is no longer available (${offer.status}).');
      }

      if (DateTime.now().toUtc().isAfter(offer.expiresAt)) {
        offer.status = 'EXPIRED';
        await BackupOffer.db.updateRow(session, offer, transaction: transaction);
        throw Exception('Offer has expired.');
      }

      offer.status = 'ACCEPTED';
      await BackupOffer.db.updateRow(session, offer, transaction: transaction);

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

      return offer;
    });
  }

  Future<List<BackupOffer>> listForTrip(Session session, int tripId) async {
    return await BackupOffer.db.find(
      session,
      where: (t) => t.tripId.equals(tripId),
    );
  }
}