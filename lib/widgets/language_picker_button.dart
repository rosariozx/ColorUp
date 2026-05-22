import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/locale_provider.dart';

class LanguagePickerButton extends ConsumerWidget {
  const LanguagePickerButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      icon: const Icon(Icons.language),
      tooltip: AppLocalizations.of(context).languagePickerTitle,
      onPressed: () => _showPicker(context, ref),
    );
  }

  Future<void> _showPicker(BuildContext context, WidgetRef ref) async {
    final current = ref.read(localeProvider);
    final t = AppLocalizations.of(context);
    final picked = await showModalBottomSheet<_PickerResult>(
      context: context,
      builder: (ctx) => SafeArea(
        child: RadioGroup<_PickerResult>(
          groupValue: _PickerResult(current),
          onChanged: (v) => Navigator.of(ctx).pop(v),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(t.languagePickerTitle, style: Theme.of(ctx).textTheme.titleMedium),
              ),
              RadioListTile<_PickerResult>(
                title: Text(t.languageSystem),
                value: const _PickerResult(null),
              ),
              RadioListTile<_PickerResult>(
                title: Text(t.languageEnglish),
                value: const _PickerResult(Locale('en')),
              ),
              RadioListTile<_PickerResult>(
                title: Text(t.languageChinese),
                value: const _PickerResult(Locale('zh')),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (picked != null) {
      await ref.read(localeProvider.notifier).setOverride(picked.locale);
    }
  }
}

class _PickerResult {
  final Locale? locale;
  const _PickerResult(this.locale);

  @override
  bool operator ==(Object other) =>
      other is _PickerResult && other.locale?.languageCode == locale?.languageCode;
  @override
  int get hashCode => locale?.languageCode.hashCode ?? 0;
}
