import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../providers/currency_provider.dart';
import 'host_screen.dart';
import '../services/edit_draft.dart';
import '../services/result_share.dart';
import '../widgets/currency_picker_button.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/primary_button.dart';
import '../widgets/result_body.dart';
import '../widgets/secondary_button.dart';

class HostResultScreen extends ConsumerWidget {
  const HostResultScreen({super.key});

  Future<void> _onCurrencyPicked(WidgetRef ref, CurrencySymbol? choice) async {
    await ref.read(currencyPreferenceProvider.notifier).set(choice);
    final String? code = ref.read(hostSessionProvider).code;
    if (code == null) return;
    final CurrencySymbol effective = ref.read(effectiveCurrencyProvider);
    await ref.read(roomRepositoryProvider)
        .updateRoomCurrency(code: code, symbol: effective);
    ref.read(hostSessionProvider.notifier).bump();
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Room room) async {
    await Navigator.of(context).push<Room>(MaterialPageRoute<Room>(
      builder: (_) => HostScreen(draft: EditDraft.from(room)),
    ));
    // Recalculate replaced the room in the repository; re-read it.
    ref.read(hostSessionProvider.notifier).bump();
  }

  void _done(BuildContext context, WidgetRef ref) {
    ref.read(hostSessionProvider.notifier).clear();
    context.go('/');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations t = AppLocalizations.of(context);
    final session = ref.watch(hostSessionProvider);
    final String? code = session.code;
    final Room? room = code == null ? null : ref.read(roomRepositoryProvider).snapshot(code);
    if (room == null || room.settlement == null) {
      return Scaffold(body: Center(child: Text(t.errorNoActiveRoom)));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(t.resultAppBar),
        automaticallyImplyLeading: false,
        actions: <Widget>[
          CurrencyPickerButton(onPicked: (c) => _onCurrencyPicked(ref, c)),
          const LanguagePickerButton(),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ResultBody(room: room),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: <Widget>[
                    PrimaryButton(
                      label: t.buttonShareImage,
                      onPressed: () => shareResultImage(context, room),
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      label: t.buttonCopyAsText,
                      onPressed: () => copyResultText(context, room),
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      label: t.buttonEditResult,
                      onPressed: () => _edit(context, ref, room),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: () => _done(context, ref),
                        child: Text(t.buttonDone),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
