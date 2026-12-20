import 'package:flutter/material.dart';
import 'cancel_reason_sheet.dart';

class RosterMember {
  final String name;
  final String role;
  String status; // confirmed, removed, pending_review

  RosterMember({
    required this.name,
    required this.role,
    this.status = 'confirmed',
  });
}

class TripRosterScreen extends StatelessWidget {
  const TripRosterScreen({
    super.key,
    required this.members,
    required this.onMemberRemoved,
  });

  final List<RosterMember> members;
  final void Function(RosterMember member, CancelSubmission submission)
      onMemberRemoved;

  Future<void> _openRemoveSheet(
    BuildContext context,
    RosterMember member,
  ) async {
    final result = await showModalBottomSheet<CancelSubmission>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CancelReasonSheet(targetName: member.name),
    );

    if (result != null) {
      onMemberRemoved(member, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Active Trip Roster',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...members.map((m) {
              final isRemoved = m.status == 'removed';
              final isPending = m.status == 'pending_review';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  child: Text(m.name[0]),
                ),
                title: Text(
                  '${m.name} (${m.role})',
                  style: TextStyle(
                    decoration:
                        isRemoved ? TextDecoration.lineThrough : null,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  isPending
                      ? 'Pending proof review'
                      : isRemoved
                          ? 'Removed'
                          : 'Confirmed',
                ),
                trailing: isRemoved || isPending
                    ? Chip(
                        label: Text(
                          isPending ? 'PENDING REVIEW' : 'REMOVED',
                          style: const TextStyle(fontSize: 11),
                        ),
                        backgroundColor: isPending
                            ? Colors.amber.withValues(alpha: 0.2)
                            : Colors.red.withValues(alpha: 0.15),
                        side: BorderSide.none,
                      )
                    : TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                        onPressed: () => _openRemoveSheet(context, m),
                        icon: const Icon(Icons.person_remove, size: 18),
                        label: const Text('Remove'),
                      ),
              );
            }),
          ],
        ),
      ),
    );
  }
}