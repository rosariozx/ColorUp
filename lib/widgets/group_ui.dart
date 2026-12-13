import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// The small visual kit shared by the group screens (spec §3): labels and
/// info text are never tappable; anything tappable is a pill or a › row.

/// Small grey bold label above a [GroupCard]. Never tappable.
class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
      child: Text(text,
          style: TextStyle(
              color: palette.muted, fontSize: 13, fontWeight: FontWeight.w700)),
    );
  }
}

/// Grey explanatory text, usually under a group. Never tappable.
/// [color] overrides the grey, e.g. for an error status line.
class InfoText extends StatelessWidget {
  final String text;
  final Color? color;
  const InfoText(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Text(text,
          style: TextStyle(color: color ?? palette.muted, fontSize: 13)),
    );
  }
}

/// Surface card with a border and radius 14; rows are separated by dividers.
class GroupCard extends StatelessWidget {
  final List<Widget> children;
  const GroupCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, thickness: 1, color: palette.border),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _RowText extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final String? tag;
  const _RowText(this.title, this.subtitle, {this.titleColor, this.tag});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Flexible(
              child: Text(title,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: titleColor)),
            ),
            if (tag != null) ...<Widget>[
              const SizedBox(width: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(tag!,
                      style: TextStyle(color: palette.muted, fontSize: 12)),
                ),
              ),
            ],
          ],
        ),
        if (subtitle != null) ...<Widget>[
          const SizedBox(height: 2),
          Text(subtitle!, style: TextStyle(color: palette.muted, fontSize: 13)),
        ],
      ],
    );
  }
}

/// A whole-row tap target with a › chevron at the right. [leading] (e.g. an
/// avatar) sits before the text; [titleColor] tints the title, e.g. loss
/// red for a destructive row.
class NavRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? trailingText;
  final Widget? leading;
  final Color? titleColor;
  final VoidCallback onTap;
  const NavRow({
    super.key,
    required this.title,
    this.subtitle,
    this.trailingText,
    this.leading,
    this.titleColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: <Widget>[
              if (leading != null) ...<Widget>[
                leading!,
                const SizedBox(width: 12),
              ],
              Expanded(
                  child: _RowText(title, subtitle, titleColor: titleColor)),
              if (trailingText != null) ...<Widget>[
                const SizedBox(width: 8),
                Text(trailingText!,
                    style: TextStyle(color: palette.muted, fontSize: 14)),
              ],
              const SizedBox(width: 8),
              Text('›', style: TextStyle(color: palette.muted, fontSize: 22)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row with text on the left and an action (usually a [PillButton]) on
/// the right. The row itself is not tappable. [tag] shows as a small grey
/// chip right after the title, e.g. a status like "Removed".
class ActionRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? tag;
  final Widget trailing;
  const ActionRow({
    super.key,
    required this.title,
    this.subtitle,
    this.tag,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: <Widget>[
            Expanded(child: _RowText(title, subtitle, tag: tag)),
            const SizedBox(width: 12),
            trailing,
          ],
        ),
      ),
    );
  }
}

enum PillKind { tinted, filled, danger }

/// Rounded pill button. [PillKind.filled] is the page's single main action;
/// [PillKind.danger] must always be confirmed by the caller.
class PillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final PillKind kind;
  const PillButton({
    super.key,
    required this.label,
    this.onPressed,
    this.kind = PillKind.tinted,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final Color accent = theme.colorScheme.primary;
    final (Color bg, Color fg) = switch (kind) {
      PillKind.tinted => (accent.withValues(alpha: 0.12), accent),
      PillKind.filled => (accent, theme.colorScheme.onPrimary),
      PillKind.danger => (palette.loss.withValues(alpha: 0.12), palette.loss),
    };
    return TextButton(
      onPressed: onPressed,
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? bg.withValues(alpha: bg.a * 0.5)
                : bg),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? fg.withValues(alpha: 0.5)
                : fg),
        minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 36)),
        padding: const WidgetStatePropertyAll<EdgeInsets>(
            EdgeInsets.symmetric(horizontal: 14)),
        shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(999))),
        textStyle: const WidgetStatePropertyAll<TextStyle>(TextStyle(
            fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 14)),
      ),
      child: Text(label),
    );
  }
}
