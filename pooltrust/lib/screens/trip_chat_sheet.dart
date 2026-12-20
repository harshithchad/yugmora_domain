import 'package:flutter/material.dart';

class LocalTripMessage {
  final String senderName;
  final String senderRole;
  final String text;
  final DateTime createdAt;

  LocalTripMessage({
    required this.senderName,
    required this.senderRole,
    required this.text,
    required this.createdAt,
  });
}

class TripChatSheet extends StatefulWidget {
  const TripChatSheet({
    super.key,
    required this.currentUserName,
    required this.currentUserRole,
    required this.graceMinutes,
    this.simulatedDelayMinutes = 0,
  });

  final String currentUserName;
  final String currentUserRole;
  final int graceMinutes;
  final int simulatedDelayMinutes;

  @override
  State<TripChatSheet> createState() => _TripChatSheetState();
}

class _TripChatSheetState extends State<TripChatSheet> {
  final TextEditingController _controller = TextEditingController();
  final List<LocalTripMessage> _messages = [
    LocalTripMessage(
      senderName: 'PoolTrust System',
      senderRole: 'system',
      text: 'Room opened for Moula Ali → Secunderabad corridor.',
      createdAt: DateTime.now().subtract(const Duration(minutes: 6)),
    ),
    LocalTripMessage(
      senderName: 'Asha',
      senderRole: 'rider',
      text: 'Heading down to the pickup point now.',
      createdAt: DateTime.now().subtract(const Duration(minutes: 3)),
    ),
  ];

  static const _quickChips = ['In traffic', '5m away', 'At pickup'];

  void _sendMessage(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      _messages.add(
        LocalTripMessage(
          senderName: widget.currentUserName,
          senderRole: widget.currentUserRole,
          text: trimmed,
          createdAt: DateTime.now(),
        ),
      );
    });
    _controller.clear();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveGrace = widget.graceMinutes + widget.simulatedDelayMinutes;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.chat_bubble_outline),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Trip Room Chat',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Pinned delay_predictor grace banner
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.amber.shade700, width: 0.8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.schedule, size: 18, color: Colors.orange),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.simulatedDelayMinutes > 0
                          ? 'Adaptive grace: ${effectiveGrace}m (+${widget.simulatedDelayMinutes}m predicted corridor delay)'
                          : 'Adaptive grace window: ${effectiveGrace}m (low delay risk)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Messages list
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                itemCount: _messages.length,
                itemBuilder: (ctx, i) {
                  final m = _messages[i];
                  final isMe = m.senderName == widget.currentUserName;
                  final isSystem = m.senderRole == 'system';

                  if (isSystem) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Center(
                        child: Text(
                          m.text,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    );
                  }

                  return Align(
                    alignment:
                        isMe ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isMe
                            ? Colors.indigo.withValues(alpha: 0.14)
                            : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${m.senderName} • ${m.senderRole}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(m.text),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Quick chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: _quickChips
                    .map(
                      (chip) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          label: Text(chip),
                          onPressed: () => _sendMessage(chip),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),

            // Input bar
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                6,
                16,
                MediaQuery.of(context).viewInsets.bottom + 12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: const InputDecoration(
                        hintText: 'Message your carpool...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: _sendMessage,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () => _sendMessage(_controller.text),
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}