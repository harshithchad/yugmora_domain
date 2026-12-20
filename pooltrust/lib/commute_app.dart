import 'package:flutter/material.dart';
import 'data/backup_ranker.dart';
import 'data/commutors.dart';
import 'data/sim_30_days.dart';
import 'screens/backup_offer_banner.dart';
import 'screens/cancel_reason_sheet.dart';
import 'screens/corridor_map_view.dart';
import 'screens/reliability_badge.dart';
import 'screens/trip_chat_sheet.dart';
import 'screens/trip_roster_screen.dart';

enum ActorRole {
  driver('Driver (Ravi)', 'driver'),
  rider('Rider (Asha)', 'rider'),
  backup('Backup (Kiran)', 'backup');

  const ActorRole(this.label, this.wireName);
  final String label;
  final String wireName;
}

class BackupCandidate {
  final String name;
  final double score;
  final int rank;
  String status; // standby, offered, accepted, expired

  BackupCandidate({
    required this.name,
    required this.score,
    required this.rank,
    this.status = 'standby',
  });
}

class DemoState {
  ActorRole activeRole = ActorRole.driver;
  double reliabilityScore = 82.0;
  int completedRides = 14;
  String tripStatus = 'planned'; // planned, cancelled, covered, noShow
  int graceMinutes = 8;
  bool runningLateUsed = false;
  bool riderCheckedIn = false;
  String? cancelReason;
  String? coveredBy;
  String proofStatus = 'none'; // none, pending, verified
  bool showBackupBanner = false;
  int backupOfferSeconds = 90;

  List<String> recentReasons = [
    'On-time check-in (Gate 2 → Metro A)',
    'Completed daily carpool',
    'Adaptive grace honored',
  ];

  List<RosterMember> roster = [
    RosterMember(name: 'Ravi', role: 'Driver'),
    RosterMember(name: 'Asha', role: 'Rider'),
    RosterMember(name: 'Kiran', role: 'Standby Backup'),
  ];

  List<BackupCandidate> backups = [
    BackupCandidate(name: 'Kiran', score: 91, rank: 1),
    BackupCandidate(name: 'Meena', score: 86, rank: 2),
  ];

  bool get hasOpenBackupOffer => backups.any((b) => b.status == 'offered');

  void addReason(String reason) {
    recentReasons.insert(0, reason);
    if (recentReasons.length > 5) {
      recentReasons.removeRange(5, recentReasons.length);
    }
  }

  void reset() {
    activeRole = ActorRole.driver;
    reliabilityScore = 82.0;
    completedRides = 14;
    tripStatus = 'planned';
    graceMinutes = 8;
    runningLateUsed = false;
    riderCheckedIn = false;
    cancelReason = null;
    coveredBy = null;
    proofStatus = 'none';
    showBackupBanner = false;
    backupOfferSeconds = 90;
    recentReasons = [
      'On-time check-in (Gate 2 → Metro A)',
      'Completed daily carpool',
      'Adaptive grace honored',
    ];
    roster = [
      RosterMember(name: 'Ravi', role: 'Driver'),
      RosterMember(name: 'Asha', role: 'Rider'),
      RosterMember(name: 'Kiran', role: 'Standby Backup'),
    ];
    backups = [
      BackupCandidate(name: 'Kiran', score: 91, rank: 1),
      BackupCandidate(name: 'Meena', score: 86, rank: 2),
    ];
  }
}

class CommuteApp extends StatelessWidget {
  const CommuteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PoolTrust',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final DemoState state = DemoState();
  int _tabIndex = 0;
  int simulatedDelay = 0;

  List<CommuterCandidate> _parseCandidates() {
    return commutersData.map((item) {
      final startParts = (item['windowStart'] as String).split(':');
      final endParts = (item['windowEnd'] as String).split(':');
      return CommuterCandidate(
        id: item['id'] as String,
        name: item['name'] as String,
        originZone: item['originZone'] as String,
        destinationZone: item['destinationZone'] as String,
        startMinutes: int.parse(startParts[0]) * 60 + int.parse(startParts[1]),
        endMinutes: int.parse(endParts[0]) * 60 + int.parse(endParts[1]),
        reliabilityScore: (item['reliabilityScore'] as num).toDouble(),
      );
    }).toList();
  }

  void _refreshBackupsFromRanker() {
    final candidates = _parseCandidates();
    if (candidates.length < 2) return;
    final topTwo = getTopTwoBackups(
      cancelledTripDriver: candidates.first,
      availableCandidates: candidates.skip(1).toList(),
    );
    state.backups = [
      for (var i = 0; i < topTwo.length; i++)
        BackupCandidate(
          name: topTwo[i].candidate.name,
          score: topTwo[i].candidate.reliabilityScore,
          rank: i + 1,
        ),
    ];
  }

  void _openChatSheet() {
    final actorName = switch (state.activeRole) {
      ActorRole.driver => 'Ravi',
      ActorRole.rider => 'Asha',
      ActorRole.backup => 'Kiran',
    };

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => TripChatSheet(
        currentUserName: actorName,
        currentUserRole: state.activeRole.wireName,
        graceMinutes: state.graceMinutes,
        simulatedDelayMinutes: simulatedDelay,
      ),
    );
  }

  void _triggerRunningLate() {
    if (state.runningLateUsed) return;
    setState(() {
      state.runningLateUsed = true;
      state.graceMinutes += 10;
      state.addReason('Running late (+10m grace used)');
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('10-minute extension applied (1 per trip).')),
    );
  }

  void _toggleRiderCheckIn() {
    setState(() {
      state.riderCheckedIn = !state.riderCheckedIn;
      state.addReason(
        state.riderCheckedIn
            ? 'Rider Asha checked in at pickup'
            : 'Rider Asha check-in cleared',
      );
    });
  }

  Future<void> _showCancelDialog() async {
    final isDriver = state.activeRole == ActorRole.driver;
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isDriver ? 'Cancel Trip' : 'Drop Seat'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isDriver
                  ? 'Cancelling under 2h causes a large score hit and pages backups immediately.'
                  : 'Dropping your seat under 2h impacts your reliability score.',
              style: const TextStyle(fontSize: 13, color: Colors.redAccent),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Reason (e.g., Flat tire, stuck in traffic)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(
              ctx,
              controller.text.trim().isEmpty
                  ? 'No reason given'
                  : controller.text.trim(),
            ),
            child: Text(isDriver ? 'Confirm Cancel' : 'Confirm Drop'),
          ),
        ],
      ),
    );

    if (reason != null) {
      setState(() {
        if (isDriver) {
          _refreshBackupsFromRanker();
          state.tripStatus = 'cancelled';
          state.cancelReason = reason;
          state.showBackupBanner = true;
          state.backupOfferSeconds = 90;
          state.reliabilityScore = (state.reliabilityScore - 14.5).clamp(0, 100);
          state.addReason('Late cancel: $reason (-14.5)');
          for (final b in state.backups) {
            b.status = 'offered';
          }
        } else {
          state.reliabilityScore = (state.reliabilityScore - 6.0).clamp(0, 100);
          state.addReason('Rider seat drop: $reason (-6.0)');
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isDriver
                  ? 'Trip cancelled. Score dropped & backups paged!'
                  : 'Seat drop recorded.',
            ),
          ),
        );
      }
    }
  }

  void _acceptBackup(BackupCandidate winner) {
    setState(() {
      for (final b in state.backups) {
        b.status = (b.name == winner.name) ? 'accepted' : 'expired';
      }
      state.tripStatus = 'covered';
      state.coveredBy = winner.name;
      state.showBackupBanner = false;
      state.addReason('Backup accepted by ${winner.name}');
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${winner.name} accepted! Other backup offer expired.'),
      ),
    );
  }

  void _declineBackup() {
    setState(() {
      state.showBackupBanner = false;
      state.addReason('Backup offer declined by ${state.activeRole.label}');
    });
  }

  void _handleRosterRemoval(RosterMember member, CancelSubmission submission) {
    setState(() {
      if (submission.requiresReview) {
        member.status = 'pending_review';
        state.proofStatus = 'pending';
        state.addReason(
          '${member.name} removed (${submission.reason}) — proof pending',
        );
      } else {
        member.status = 'removed';
        state.reliabilityScore = (state.reliabilityScore - 10).clamp(0, 100);
        state.addReason('${member.name} removed: ${submission.reason}');
      }
      state.showBackupBanner = true;
      state.backupOfferSeconds = 90;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHomeAndTripTab(),
      _buildBackupsTab(),
      _buildSimTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('PoolTrust'),
        actions: [
          IconButton(
            tooltip: 'Trip Chat',
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: _openChatSheet,
          ),
          IconButton(
            tooltip: 'Reset Demo',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {
              simulatedDelay = 0;
              state.reset();
              _tabIndex = 0;
            }),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<ActorRole>(
              value: state.activeRole,
              items: ActorRole.values
                  .map(
                    (role) => DropdownMenuItem(
                      value: role,
                      child: Text(role.label),
                    ),
                  )
                  .toList(),
              onChanged: (role) {
                if (role == null) return;
                setState(() {
                  state.activeRole = role;
                  if (role == ActorRole.backup && state.hasOpenBackupOffer) {
                    state.showBackupBanner = true;
                  }
                });
              },
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          _buildSharedGraceChrome(),
          Expanded(child: pages[_tabIndex]),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.directions_car),
            label: 'Today',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: state.hasOpenBackupOffer,
              label: const Text('1'),
              child: const Icon(Icons.people_alt),
            ),
            label: 'Backups',
          ),
          const NavigationDestination(icon: Icon(Icons.science), label: 'Sim'),
        ],
      ),
    );
  }

  /// Shared chrome visible across role switches.
  Widget _buildSharedGraceChrome() {
    final effectiveGrace = state.graceMinutes + simulatedDelay;
    return Material(
      color: Colors.amber.withValues(alpha: 0.16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.shield_outlined, size: 18, color: Colors.orange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${state.activeRole.label} • Grace ${effectiveGrace}m • Moula Ali → Secunderabad',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _openChatSheet,
              icon: const Icon(Icons.forum_outlined, size: 16),
              label: const Text('Chat'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeAndTripTab() {
    Color statusColor = Colors.green;
    if (state.tripStatus == 'cancelled' || state.tripStatus == 'noShow') {
      statusColor = Colors.red;
    }
    if (state.tripStatus == 'covered') statusColor = Colors.indigo;

    final role = state.activeRole;
    final topBackup =
        state.backups.isNotEmpty ? state.backups.first.name : 'Kiran';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ReliabilityBadgeCard(
          score: state.reliabilityScore,
          recentReasons: state.recentReasons,
          proofStatus: state.proofStatus,
        ),
        const SizedBox(height: 12),
        if (state.showBackupBanner || role == ActorRole.backup) ...[
          BackupOfferBanner(
            driverName: topBackup,
            corridor: 'Moula Ali → Secunderabad',
            detourDeltaMinutes: 3,
            secondsRemaining: state.backupOfferSeconds,
            onAccept: () {
              final target = state.backups.isNotEmpty
                  ? state.backups.first
                  : BackupCandidate(name: 'Kiran', score: 91, rank: 1);
              _acceptBackup(target);
            },
            onDecline: _declineBackup,
          ),
          const SizedBox(height: 12),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Moula Ali → Secunderabad',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Chip(
                      label: Text(state.tripStatus.toUpperCase()),
                      backgroundColor: statusColor.withValues(alpha: 0.15),
                      side: BorderSide.none,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text('Pickup: 08:00 AM • Daily Carpool'),
                if (state.cancelReason != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Cancelled: "${state.cancelReason}" (Late-cancel flag set)',
                    style: const TextStyle(color: Colors.red, fontSize: 13),
                  ),
                ],
                if (state.coveredBy != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Covered by backup: ${state.coveredBy} (08:00 AM pickup confirmed)',
                    style: const TextStyle(
                      color: Colors.indigo,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                _buildRoleActions(role),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TripRosterScreen(
          members: state.roster,
          onMemberRemoved: role == ActorRole.driver
              ? _handleRosterRemoval
              : (_, __) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Only the driver can remove roster members.'),
                    ),
                  );
                },
        ),
      ],
    );
  }

  Widget _buildRoleActions(ActorRole role) {
    switch (role) {
      case ActorRole.driver:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: (state.tripStatus != 'planned' || state.runningLateUsed)
                    ? null
                    : _triggerRunningLate,
                icon: const Icon(Icons.schedule),
                label: Text(
                  state.runningLateUsed ? '+10m Used' : 'Running Late (+10m)',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed:
                    state.tripStatus != 'planned' ? null : _showCancelDialog,
                icon: const Icon(Icons.cancel),
                label: const Text('Cancel Trip'),
              ),
            ),
          ],
        );
      case ActorRole.rider:
        return Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: _toggleRiderCheckIn,
                icon: Icon(
                  state.riderCheckedIn
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                ),
                label: Text(
                  state.riderCheckedIn ? 'Checked In' : 'Check In Pickup',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                onPressed: _showCancelDialog,
                icon: const Icon(Icons.exit_to_app),
                label: const Text('Drop Seat'),
              ),
            ),
          ],
        );
      case ActorRole.backup:
        final canClaim = state.hasOpenBackupOffer || state.showBackupBanner;
        return Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: canClaim
                    ? () {
                        final target = state.backups.isNotEmpty
                            ? state.backups.first
                            : BackupCandidate(name: 'Kiran', score: 91, rank: 1);
                        _acceptBackup(target);
                      }
                    : null,
                icon: const Icon(Icons.verified_user),
                label: const Text('Claim Open Seat'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _tabIndex = 1),
                child: const Text('View Queue'),
              ),
            ),
          ],
        );
    }
  }

  Widget _buildBackupsTab() {
    final isBackup = state.activeRole == ActorRole.backup;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: state.hasOpenBackupOffer
              ? Colors.amber.withValues(alpha: 0.15)
              : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.hasOpenBackupOffer
                      ? 'OPEN SEAT — FIRST TO ACCEPT WINS'
                      : state.coveredBy != null
                          ? 'SEAT CLAIMED BY ${state.coveredBy!.toUpperCase()}'
                          : 'PRE-QUALIFIED BACKUPS (STANDBY)',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Moula Ali → Secunderabad • 08:00 AM',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  isBackup
                      ? 'You are viewing as Standby Backup. Accept an offered seat to cover the corridor.'
                      : 'Ranked by zone match, time overlap, and reliability score.',
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...state.backups.map((candidate) {
          Color chipColor = Colors.grey;
          if (candidate.status == 'offered') chipColor = Colors.orange;
          if (candidate.status == 'accepted') chipColor = Colors.green;
          if (candidate.status == 'expired') chipColor = Colors.red;

          final showAccept = candidate.status == 'offered' && isBackup;

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: CircleAvatar(child: Text('#${candidate.rank}')),
              title: Text(
                '${candidate.name} (Score: ${candidate.score.toStringAsFixed(0)})',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text('Status: ${candidate.status.toUpperCase()}'),
              trailing: showAccept
                  ? FilledButton(
                      onPressed: () => _acceptBackup(candidate),
                      child: const Text('Accept Seat'),
                    )
                  : Chip(
                      label: Text(candidate.status.toUpperCase()),
                      backgroundColor: chipColor.withValues(alpha: 0.15),
                      side: BorderSide.none,
                    ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildSimTab() {
    final label =
        sim30DaysData['label'] as String? ?? 'Synthetic 30-Day Simulation';
    final summary = sim30DaysData['summary'] as Map<String, dynamic>;
    final baselineAvg = (summary['avgBaselineCompletionPct'] as num).toDouble();
    final systemAvg = (summary['avgWithSystemCompletionPct'] as num).toDouble();
    final days = sim30DaysData['days'] as List;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Live Event Triggers',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: () {
                setState(() {
                  _refreshBackupsFromRanker();
                  state.tripStatus = 'cancelled';
                  state.cancelReason = 'Simulated T-2h driver cancel';
                  state.showBackupBanner = true;
                  state.backupOfferSeconds = 90;
                  state.reliabilityScore = (state.reliabilityScore - 14.5)
                      .clamp(0, 100);
                  state.addReason('Simulated T-2h cancel (-14.5)');
                  for (final b in state.backups) {
                    b.status = 'offered';
                  }
                  _tabIndex = 0;
                });
              },
              icon: const Icon(Icons.bolt),
              label: const Text('Driver cancels at T-2h'),
            ),
            FilledButton.tonalIcon(
              onPressed: () {
                setState(() {
                  state.tripStatus = 'noShow';
                  state.cancelReason = 'No check-in 5m past ETA (No-Show)';
                  state.reliabilityScore = (state.reliabilityScore - 20.0)
                      .clamp(0, 100);
                  state.addReason('Rider no-show (-20.0)');
                  _tabIndex = 0;
                });
              },
              icon: const Icon(Icons.person_off),
              label: const Text('Rider no-shows'),
            ),
            FilledButton.tonalIcon(
              onPressed: () {
                setState(() {
                  state.graceMinutes = 18;
                  state.runningLateUsed = true;
                  state.addReason('Monday 8 AM delay window');
                  _tabIndex = 0;
                });
              },
              icon: const Icon(Icons.schedule),
              label: const Text('Test Monday 8 AM delay'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        CorridorMapView(
          onDelayChanged: (m) => setState(() => simulatedDelay = m),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Chip(
                      label: const Text(
                        'SYNTHETIC DATA',
                        style: TextStyle(fontSize: 11),
                      ),
                      backgroundColor: Colors.purple.withValues(alpha: 0.15),
                      side: BorderSide.none,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _metricBox(
                        'Without System',
                        '${baselineAvg.toStringAsFixed(1)}%',
                        Colors.grey,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _metricBox(
                        'With PoolTrust',
                        '${systemAvg.toStringAsFixed(1)}%',
                        Colors.green,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  '30-Day Completion Rate (Grey = Baseline, Green = PoolTrust)',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 140,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: days.map((d) {
                      final base = (d['baselineCompletionPct'] as num)
                          .toDouble();
                      final sys =
                          (d['withSystemCompletionPct'] as num? ?? systemAvg)
                              .toDouble();
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Expanded(
                                        child: Container(
                                          height: (base / 100) * 120,
                                          color: Colors.grey.shade400,
                                        ),
                                      ),
                                      Expanded(
                                        child: Container(
                                          height: (sys / 100) * 120,
                                          color: Colors.green,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _metricBox(String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}