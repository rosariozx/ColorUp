import 'package:flutter/material.dart';
import '../theme/app_palette.dart';

/// A bounded − / value / + stepper for small integer counts (e.g. buy-ins).
class StepperField extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const StepperField({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 20,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;

    Widget btn(String glyph, Key key, VoidCallback? onTap) {
      return InkWell(
        key: key,
        onTap: onTap,
        child: Container(
          width: 48,
          padding: const EdgeInsets.symmetric(vertical: 11),
          alignment: Alignment.center,
          color: palette.surfaceAlt,
          child: Text(
            glyph,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: onTap == null ? palette.muted : theme.colorScheme.primary,
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: <Widget>[
          btn('−', const Key('stepperMinus'),
              value > min ? () => onChanged(value - 1) : null),
          Expanded(
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'DMMono',
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          btn('+', const Key('stepperPlus'),
              value < max ? () => onChanged(value + 1) : null),
        ],
      ),
    );
  }
}
