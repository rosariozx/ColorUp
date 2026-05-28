import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/room.dart';
import '../providers/currency_provider.dart';
import '../theme/app_palette.dart';

/// Small app-bar button showing the active currency glyph. Tapping opens a
/// sheet (Auto + ¥ / \$ / € / £) and calls [onPicked] with the chosen value
/// (null = Auto). Sheet dismissal without a tap does NOT call [onPicked].
class CurrencyPickerButton extends ConsumerWidget {
  final void Function(CurrencySymbol? override) onPicked;
  const CurrencyPickerButton({super.key, required this.onPicked});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CurrencySymbol effective = ref.watch(effectiveCurrencyProvider);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        key: const Key('currencyButton'),
        onTap: () => _openSheet(context),
        borderRadius: BorderRadius.circular(9),
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: palette.border),
          ),
          child: Text(
            effective.glyph,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openSheet(BuildContext context) async {
    final _Choice? result = await showModalBottomSheet<_Choice>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                'Currency', // TODO(i18n)
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            ListTile(
              title: const Text('Auto'), // TODO(i18n)
              subtitle: const Text('From your device region.'), // TODO(i18n)
              onTap: () => Navigator.of(ctx).pop(const _Choice(null)),
            ),
            for (final entry in const <MapEntry<CurrencySymbol, String>>[
              MapEntry(CurrencySymbol.yuan, 'Yuan'),
              MapEntry(CurrencySymbol.dollar, 'Dollar'),
              MapEntry(CurrencySymbol.euro, 'Euro'),
              MapEntry(CurrencySymbol.pound, 'Pound'),
            ])
              ListTile(
                leading: SizedBox(
                  width: 22,
                  child: Center(
                    child: Text(
                      entry.key.glyph,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
                title: Text(entry.value), // TODO(i18n)
                onTap: () => Navigator.of(ctx).pop(_Choice(entry.key)),
              ),
          ],
        ),
        ),
      ),
    );
    if (result == null) return; // dismissed
    onPicked(result.value);
  }
}

class _Choice {
  final CurrencySymbol? value;
  const _Choice(this.value);
}
