import 'package:flutter/material.dart';
import '../theme/app_palette.dart';

/// Small calendar-style tile (54×54 square) showing month abbrev over day.
/// Used as the leading element in History rows.
class CalendarTile extends StatelessWidget {
  final DateTime date;
  const CalendarTile({super.key, required this.date});

  static const List<String> _months = <String>[
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            _months[date.month - 1],
            style: TextStyle(
              fontSize: 9.5,
              letterSpacing: 1.1,
              color: palette.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            '${date.day}',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: theme.colorScheme.onSurface,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}
