import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

class RoomCodeDisplay extends StatelessWidget {
  final String code;
  final String joinUrl;
  const RoomCodeDisplay({super.key, required this.code, required this.joinUrl});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('ROOM CODE', style: TextStyle(fontSize: 11, color: Colors.white54, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Text(code, style: const TextStyle(fontSize: 44, fontFamily: 'Menlo', letterSpacing: 8)),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton(
                onPressed: () => Clipboard.setData(ClipboardData(text: joinUrl)),
                child: const Text('Copy join link'),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(joinUrl, style: const TextStyle(fontSize: 12, color: Colors.white54), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: Container(
              padding: const EdgeInsets.all(8),
              color: Colors.white,
              child: QrImageView(data: joinUrl, version: QrVersions.auto, size: 220),
            ),
          ),
        ],
      ),
    );
  }
}
