import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_palette.dart';
import 'chip_mark.dart';

/// A Clean Slate connecting loader: chip mark + cycling status caption +
/// skeleton-bar shimmer. Owns no timeout — the screen swaps it for a
/// [WifiErrorPanel] if connection takes too long.
class BrandedLoader extends StatefulWidget {
  final List<String> messages;
  final Duration interval;
  const BrandedLoader({
    super.key,
    required this.messages,
    this.interval = const Duration(milliseconds: 1600),
  });

  @override
  State<BrandedLoader> createState() => _BrandedLoaderState();
}

class _BrandedLoaderState extends State<BrandedLoader> {
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.messages.length > 1) {
      _timer = Timer.periodic(widget.interval, (_) {
        if (!mounted) return;
        setState(() => _i = (_i + 1) % widget.messages.length);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final Color accent = theme.colorScheme.primary;
    final Color bg = theme.scaffoldBackgroundColor;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ChipMark(
            size: 48,
            rimColor: accent,
            rimAltColor: Color.lerp(accent, bg, 0.55)!,
            faceColor: accent,
            cutColor: bg,
          ),
          const SizedBox(height: 12),
          Text(
            widget.messages.isEmpty ? '' : widget.messages[_i],
            style: TextStyle(color: palette.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          _SkeletonBar(width: 180, color: palette.surfaceAlt),
          const SizedBox(height: 6),
          _SkeletonBar(width: 140, color: palette.surfaceAlt),
        ],
      ),
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  final double width;
  final Color color;
  const _SkeletonBar({required this.width, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 8,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
    );
  }
}
