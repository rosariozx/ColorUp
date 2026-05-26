import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_palette.dart';

/// Clean Slate text field: uppercase label, optional hint, optional suffix,
/// optional inline error (red ring + message). Numeric mode shows a number
/// keypad and digits-only input.
class AppField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool numeric;
  final bool decimal;
  final bool enabled;
  final String? hint;
  final String? suffix;
  final String? prefix;
  final String? errorText;

  const AppField({
    super.key,
    required this.label,
    required this.controller,
    this.numeric = false,
    this.decimal = false,
    this.enabled = true,
    this.hint,
    this.suffix,
    this.prefix,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final bool hasError = errorText != null;
    final Color borderColor = hasError ? palette.loss : palette.border;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10,
              letterSpacing: 1.0,
              fontWeight: FontWeight.w600,
              color: palette.muted,
            ),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                hint!,
                style: TextStyle(fontSize: 11, color: palette.muted),
              ),
            ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: decimal
                ? const TextInputType.numberWithOptions(decimal: true)
                : (numeric ? TextInputType.number : TextInputType.text),
            inputFormatters: decimal
                ? <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                  ]
                : (numeric
                    ? <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly]
                    : null),
            style: const TextStyle(fontFamily: 'DMMono'),
            decoration: InputDecoration(
              filled: true,
              fillColor: theme.colorScheme.surface,
              prefixText: prefix,
              suffixText: suffix,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: hasError ? palette.loss : theme.colorScheme.primary,
                  width: 1.5,
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: borderColor),
              ),
            ),
          ),
          if (hasError)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                errorText!,
                style: TextStyle(fontSize: 11, color: palette.loss),
              ),
            ),
        ],
      ),
    );
  }
}

/// Back-compat alias for existing call sites (migrated to [AppField] in Stage 2).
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
    return AppField(
      label: label,
      controller: controller,
      numeric: numeric,
      enabled: enabled,
    );
  }
}
