import 'package:flutter/material.dart';

class ReliabilityBadgeCard extends StatelessWidget {
  const ReliabilityBadgeCard({
    super.key,
    required this.score,
    required this.recentReasons,
    required this.proofStatus, // 'none', 'pending', 'verified'
  });

  final double score;
  final List<String> recentReasons;
  final String proofStatus;

  String get _tierLabel {
    if (score >= 90) return 'Highly reliable';
    if (score >= 75) return 'Reliable';
    return 'Building';
  }

  Color get _tierColor {
    if (score >= 90) return Colors.green;
    if (score >= 75) return Colors.blue;
    return Colors.orange;
  }

  Widget _buildProofPill() {
    if (proofStatus == 'verified') {
      return Chip(
        avatar: const Icon(Icons.verified, size: 16, color: Colors.green),
        label: const Text('Verified', style: TextStyle(fontSize: 12)),
        backgroundColor: Colors.green.withValues(alpha: 0.14),
        side: BorderSide.none,
        visualDensity: VisualDensity.compact,
      );
    }
    if (proofStatus == 'pending') {
      return Chip(
        avatar: const Icon(Icons.hourglass_top, size: 16, color: Colors.amber),
        label: const Text('Pending review', style: TextStyle(fontSize: 12)),
        backgroundColor: Colors.amber.withValues(alpha: 0.2),
        side: BorderSide.none,
        visualDensity: VisualDensity.compact,
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final top5 = recentReasons.take(5).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: _tierColor.withValues(alpha: 0.15),
                  child: Text(
                    score.toStringAsFixed(0),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: _tierColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Chip(
                            label: Text(_tierLabel),
                            backgroundColor: _tierColor.withValues(alpha: 0.15),
                            side: BorderSide.none,
                            visualDensity: VisualDensity.compact,
                          ),
                          _buildProofPill(),
                        ],
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Time-decayed reliability (30-day half-life)',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (top5.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Last 5 score reasons:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              ...top5.map(
                (r) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    children: [
                      const Icon(Icons.circle, size: 6, color: Colors.black45),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(r, style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}