import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LabeledField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool numeric;
  final bool enabled;
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.numeric = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.5))),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: numeric ? TextInputType.number : TextInputType.text,
            inputFormatters: numeric ? [FilteringTextInputFormatter.digitsOnly] : null,
            decoration: InputDecoration(
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
        ],
      ),
    );
  }
}
