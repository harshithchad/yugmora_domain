import 'package:serverpod/serverpod.dart';
import '../generated/protocol.dart';

class CrewEndpoint extends Endpoint {
  /// Rotates to the next driver in the crew, or returns a split-cab fallback.
  Future<String> handleDriverDrop(Session session, int crewId, int droppedDriverId) async {
    final crew = await Crew.db.findById(session, crewId);
    if (crew == null || crew.memberIds.isEmpty) {
      return 'Split cab fallback: no crew members available.';
    }

    for (int i = 1; i <= crew.memberIds.length; i++) {
      final nextIndex = (crew.rotationCounter + i) % crew.memberIds.length;
      final candidateId = crew.memberIds[nextIndex];
      if (candidateId != droppedDriverId) {
        crew.rotationCounter = nextIndex;
        await Crew.db.updateRow(session, crew);
        final user = await AppUser.db.findById(session, candidateId);
        return 'Offered drive to next in rotation: ${user?.name ?? 'User $candidateId'}';
      }
    }

    return 'Split cab fallback: no crew member can drive today.';
  }
}