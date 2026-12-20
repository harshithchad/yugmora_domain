import 'dart:async';
import 'package:flutter/material.dart';

class CorridorStop {
  final String label;
  final double lat;
  final double lng;

  const CorridorStop(this.label, this.lat, this.lng);
}

/// Simulated Moula Ali → Secunderabad corridor replay with delay toggle.
/// Built with pure Flutter so it runs on Chrome immediately without extra map packages.
class CorridorMapView extends StatefulWidget {
  const CorridorMapView({
    super.key,
    required this.onDelayChanged,
  });

  final ValueChanged<int> onDelayChanged;

  @override
  State<CorridorMapView> createState() => _CorridorMapViewState();
}

class _CorridorMapViewState extends State<CorridorMapView> {
  static const List<CorridorStop> _stops = [
    CorridorStop('Moula Ali Housing Board', 17.4660, 78.5565),
    CorridorStop('Moula Ali Kaman', 17.4612, 78.5498),
    CorridorStop('Neredmet', 17.4718, 78.5380),
    CorridorStop('Safilguda', 17.4562, 78.5345),
    CorridorStop('Anandbagh', 17.4510, 78.5372),
    CorridorStop('Malkajgiri', 17.4485, 78.5290),
    CorridorStop('Tarnaka X Roads', 17.4283, 78.5320),
    CorridorStop('Mettuguda Metro', 17.4354, 78.5205),
    CorridorStop('Chilkalguda', 17.4295, 78.5085),
    CorridorStop('Secunderabad East', 17.4337, 78.5018),
    CorridorStop('Secunderabad Junction', 17.4344, 78.5013),
  ];

  int _currentStop = 0;
  int _simulatedDelayMinutes = 0;
  bool _playing = false;
  Timer? _timer;

  void _togglePlay() {
    if (_playing) {
      _timer?.cancel();
      setState(() => _playing = false);
      return;
    }

    setState(() => _playing = true);
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) return;
      setState(() {
        _currentStop = (_currentStop + 1) % _stops.length;
      });
    });
  }

  void _setDelay(int minutes) {
    setState(() => _simulatedDelayMinutes = minutes);
    widget.onDelayChanged(minutes);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _stops[_currentStop];
    final progress = (_currentStop + 1) / _stops.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.route, color: Colors.indigo),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Corridor Replay: Moula Ali → Secunderabad',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: _togglePlay,
                  icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                  label: Text(_playing ? 'Pause' : 'Replay'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Simulated route progress bar
            LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              borderRadius: BorderRadius.circular(6),
            ),
            const SizedBox(height: 10),

            Text(
              'Current stop (${_currentStop + 1}/${_stops.length}): ${active.label}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              'GPS: ${active.lat.toStringAsFixed(4)}, ${active.lng.toStringAsFixed(4)}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 14),

            // Stop chips
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(_stops.length, (i) {
                final isActive = i == _currentStop;
                return ChoiceChip(
                  label: Text(
                    _stops[i].label,
                    style: const TextStyle(fontSize: 11),
                  ),
                  selected: isActive,
                  onSelected: (_) => setState(() => _currentStop = i),
                );
              }),
            ),
            const Divider(height: 24),

            // Simulated delay toggle
            const Text(
              'simulatedDelayMinutes (demo toggle)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('0m')),
                ButtonSegment(value: 5, label: Text('+5m')),
                ButtonSegment(value: 10, label: Text('+10m')),
                ButtonSegment(value: 15, label: Text('+15m')),
              ],
              selected: {_simulatedDelayMinutes},
              onSelectionChanged: (selection) => _setDelay(selection.first),
            ),
          ],
        ),
      ),
    );
  }
}