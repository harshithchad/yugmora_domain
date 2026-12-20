import 'package:flutter/material.dart';

class CancelSubmission {
  final String reason;
  final String? proofFileName;
  final String? proofSha256;
  final bool requiresReview;

  CancelSubmission({
    required this.reason,
    this.proofFileName,
    this.proofSha256,
    this.requiresReview = false,
  });
}

class CancelReasonSheet extends StatefulWidget {
  const CancelReasonSheet({
    super.key,
    required this.targetName,
  });

  final String targetName;

  @override
  State<CancelReasonSheet> createState() => _CancelReasonSheetState();
}

class _CancelReasonSheetState extends State<CancelReasonSheet> {
  static const _reasons = [
    'Vehicle breakdown / Flat tire',
    'Medical emergency',
    'Severe traffic / Road block',
    'Other',
  ];

  String _selectedReason = _reasons.first;
  String? _proofFile;
  String? _mockSha256;

  bool get _needsProof => _selectedReason != 'Other';

  void _pickMockProof() {
    setState(() {
      _proofFile = 'proof_${DateTime.now().millisecondsSinceEpoch}.jpg';
      _mockSha256 =
          'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Remove / Cancel: ${widget.targetName}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Select a cancellation reason. Verified driver proof prevents a score penalty.',
              style: TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedReason,
              decoration: const InputDecoration(
                labelText: 'CancellationReason',
                border: OutlineInputBorder(),
              ),
              items: _reasons
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (val) {
                if (val == null) return;
                setState(() {
                  _selectedReason = val;
                  if (val == 'Other') {
                    _proofFile = null;
                    _mockSha256 = null;
                  }
                });
              },
            ),
            const SizedBox(height: 12),

            // Conditional proof picker
            if (_needsProof) ...[
              OutlinedButton.icon(
                onPressed: _pickMockProof,
                icon: const Icon(Icons.upload_file),
                label: Text(
                  _proofFile == null ? 'Attach Proof Photo (optional)' : 'Proof Attached',
                ),
              ),
              if (_proofFile != null && _mockSha256 != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'File: $_proofFile',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'SHA-256: ${_mockSha256!.substring(0, 24)}...',
                        style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ] else
              const Text(
                'Note: "Other" cancellations are never exempt from score impact.',
                style: TextStyle(fontSize: 12, color: Colors.deepOrange),
              ),

            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Keep'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Colors.red),
                    onPressed: () {
                      Navigator.pop(
                        context,
                        CancelSubmission(
                          reason: _selectedReason,
                          proofFileName: _proofFile,
                          proofSha256: _mockSha256,
                          requiresReview: _proofFile != null && _needsProof,
                        ),
                      );
                    },
                    child: const Text('Confirm Remove'),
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