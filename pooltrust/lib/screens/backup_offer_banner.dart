import 'dart:async';
import 'package:flutter/material.dart';

class BackupOfferBanner extends StatefulWidget {
  const BackupOfferBanner({
    super.key,
    required this.driverName,
    required this.corridor,
    required this.detourDeltaMinutes,
    required this.secondsRemaining,
    required this.onAccept,
    required this.onDecline,
  });

  final String driverName;
  final String corridor;
  final int detourDeltaMinutes;
  final int secondsRemaining;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  State<BackupOfferBanner> createState() => _BackupOfferBannerState();
}

class _BackupOfferBannerState extends State<BackupOfferBanner> {
  late int _secondsLeft;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _secondsLeft = widget.secondsRemaining;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        _timer?.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatCountdown(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final expired = _secondsLeft == 0;

    return Card(
      color: expired
          ? Colors.grey.shade200
          : Colors.amber.withValues(alpha: 0.2),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.flash_on, color: Colors.deepOrange),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'LIVE BACKUP OFFER',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                Chip(
                  label: Text(
                    expired ? 'EXPIRED' : _formatCountdown(_secondsLeft),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  backgroundColor: expired
                      ? Colors.red.withValues(alpha: 0.15)
                      : Colors.deepOrange.withValues(alpha: 0.15),
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${widget.driverName} • ${widget.corridor}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              'Detour delta: +${widget.detourDeltaMinutes} min',
              style: const TextStyle(fontSize: 12, color: Colors.black87),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: expired ? null : widget.onDecline,
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: expired ? null : widget.onAccept,
                    child: const Text('Accept'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}