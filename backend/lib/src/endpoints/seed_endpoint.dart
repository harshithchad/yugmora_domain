import 'package:serverpod/serverpod.dart';
import '../generated/protocol.dart';

class SeedEndpoint extends Endpoint {
  /// Seeds 4 demo users (driver, rider, 2 backups), 1 pairing, and 1 trip 50 mins from now.
  Future<String> loadDemoData(Session session) async {
    final driver = await AppUser.db.insertRow(
      session,
      AppUser(name: 'Ravi (Driver)', phone: '9000000001', verifiedGroup: 'Campus', role: 'driver', reliabilityScore: 88.0, completedCount: 14),
    );
    final rider = await AppUser.db.insertRow(
      session,
      AppUser(name: 'Asha (Rider)', phone: '9000000002', verifiedGroup: 'Campus', role: 'rider', reliabilityScore: 84.0, completedCount: 11),
    );
    final backup1 = await AppUser.db.insertRow(
      session,
      AppUser(name: 'Kiran (Backup 1)', phone: '9000000003', verifiedGroup: 'Campus', role: 'driver', reliabilityScore: 91.0, completedCount: 18),
    );
    final backup2 = await AppUser.db.insertRow(
      session,
      AppUser(name: 'Meera (Backup 2)', phone: '9000000004', verifiedGroup: 'Campus', role: 'driver', reliabilityScore: 79.0, completedCount: 7),
    );

    final driverTemplate = await CommuteTemplate.db.insertRow(
      session,
      CommuteTemplate(userId: driver.id!, originZone: 'Gate 2', destinationZone: 'Metro A', windowStart: '08:00', windowEnd: '08:30', daysOfWeek: [1, 2, 3, 4, 5], rideType: 'car'),
    );
    await CommuteTemplate.db.insertRow(
      session,
      CommuteTemplate(userId: backup1.id!, originZone: 'Gate 2', destinationZone: 'Metro A', windowStart: '08:00', windowEnd: '08:30', daysOfWeek: [1, 2, 3, 4, 5], rideType: 'car'),
    );
    await CommuteTemplate.db.insertRow(
      session,
      CommuteTemplate(userId: backup2.id!, originZone: 'Gate 2', destinationZone: 'Metro A', windowStart: '08:00', windowEnd: '08:30', daysOfWeek: [1, 2, 3, 4, 5], rideType: 'bike'),
    );

    final pairing = await Pairing.db.insertRow(
      session,
      Pairing(driverId: driver.id!, riderIds: [rider.id!], templateId: driverTemplate.id!, status: 'active'),
    );

    final trip = await TripInstance.db.insertRow(
      session,
      TripInstance(
        pairingId: pairing.id!,
        date: '2026-12-19',
        scheduledTime: DateTime.now().toUtc().add(const Duration(minutes: 50)),
        status: 'planned',
      ),
    );

    return 'Seeded! tripId=${trip.id}, driverId=${driver.id}, riderId=${rider.id}';
  }
}