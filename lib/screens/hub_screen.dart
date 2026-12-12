import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../providers/currency_provider.dart';
import '../theme/app_palette.dart';
import '../widgets/chip_mark.dart';
import '../widgets/currency_picker_button.dart';
import '../widgets/hub_menu_button.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/resume_banner.dart';

class HubScreen extends ConsumerWidget {
  const HubScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final AppLocalizations t = AppLocalizations.of(context);
    final String? activeCode = ref.read(hostSessionProvider).code;
    if (activeCode != null) {
      final palette = Theme.of(context).extension<AppPalette>()!;
      final bool? ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(t.discardActiveTitle),
          content: Text(t.discardActiveBody),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t.discardActiveCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: palette.loss),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t.discardActiveConfirm),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      await ref.read(roomRepositoryProvider).removeRoom(activeCode);
      ref.read(hostSessionProvider.notifier).clear();
    }
    if (!context.mounted) return;
    context.push('/create');
  }

  Future<void> _onCurrencyPicked(
      WidgetRef ref, CurrencySymbol? choice) async {
    await ref.read(currencyPreferenceProvider.notifier).set(choice);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final session = ref.watch(hostSessionProvider);
    final String? activeCode = session.code;
    final Room? activeRoom = activeCode == null
        ? null
        : ref.read(roomRepositoryProvider).snapshot(activeCode);
    final int activePlayerCount = activeRoom?.players.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: <Widget>[
          CurrencyPickerButton(onPicked: (c) => _onCurrencyPicked(ref, c)),
          const LanguagePickerButton(),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            // Menu fills the full height and centers its own block on the
            // vertical midline, so the options are screen-centered regardless
            // of the hero above them.
            Positioned(
              left: 18,
              right: 18,
              top: 0,
              bottom: 0,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (activeCode != null) ...<Widget>[
                    ResumeBanner(
                      code: activeCode,
                      playerCount: activePlayerCount,
                      onTap: () => context.push('/room'),
                    ),
                    const SizedBox(height: 14),
                  ],
                  HubMenuButton(
                    label: t.hubMenuCreate,
                    variant: HubMenuVariant.primary,
                    onTap: () => _create(context, ref),
                  ),
                  const SizedBox(height: 12),
                  HubMenuButton(
                    label: t.hubMenuJoin,
                    variant: HubMenuVariant.disabled,
                    onTap: () {},
                  ),
                  const SizedBox(height: 12),
                  HubMenuButton(
                    label: t.hubMenuHistory,
                    variant: HubMenuVariant.outline,
                    icon: Icons.access_time,
                    onTap: () => context.push('/history'),
                  ),
                  const SizedBox(height: 12),
                  HubMenuButton(
                    label: t.hubMenuGroup,
                    variant: HubMenuVariant.outline,
                    icon: Icons.groups_outlined,
                    onTap: () => context.push('/group'),
                  ),
                ],
              ),
            ),
            // Hero pinned in the upper area, horizontally centered. Sits
            // independently of the menu (which centers on the midline), so
            // nudging this down does not push the options down.
            Positioned(
              left: 18,
              right: 18,
              top: 72,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ChipMark(
                    size: 62,
                    rimColor: theme.colorScheme.primary,
                    rimAltColor: Color.lerp(
                      theme.colorScheme.primary,
                      theme.scaffoldBackgroundColor,
                      0.55,
                    )!,
                    faceColor: theme.colorScheme.primary,
                    cutColor: theme.scaffoldBackgroundColor,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    t.appTitle,
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontSize: 30,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.landingSubtitle,
                    style: TextStyle(color: palette.muted, fontSize: 13),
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
