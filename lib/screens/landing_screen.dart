import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../widgets/labeled_field.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/primary_button.dart';

class LandingScreen extends ConsumerStatefulWidget {
  const LandingScreen({super.key});
  @override
  ConsumerState<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends ConsumerState<LandingScreen> {
  final startingAmount = TextEditingController(text: '1000');
  final chipsPerUnit = TextEditingController(text: '50');
  static const _currency = CurrencySymbol.dollar;
  String? error;
  bool creating = false;
  bool _enforceHostLocale = false;

  @override
  void dispose() {
    startingAmount.dispose();
    chipsPerUnit.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    setState(() {
      error = null;
      creating = true;
    });
    try {
      final repo = ref.read(roomRepositoryProvider);
      final code = await repo.createRoom(
        startingAmount: int.parse(startingAmount.text),
        chipsPerUnit: int.parse(chipsPerUnit.text).toDouble(),
        currencySymbol: _currency,
        hostLocale:
            _enforceHostLocale ? Localizations.localeOf(context).languageCode : null,
      );

      final server = ref.read(embeddedServerProvider);
      if (server.port == null) await server.start();

      ref.read(hostSessionProvider.notifier).setCode(code);
      if (mounted) context.go('/room');
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: const [LanguagePickerButton()],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ListView(
            children: [
              const SizedBox(height: 12),
              Text(t.appTitle, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(t.landingSubtitle, style: const TextStyle(color: Colors.white54)),
              const SizedBox(height: 28),
              Text(t.createRoomHeader, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              const SizedBox(height: 12),
              LabeledField(label: t.fieldChipsPerBuyIn, controller: startingAmount, numeric: true),
              LabeledField(label: t.fieldChipsPerUnit, controller: chipsPerUnit, numeric: true),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(t.toggleEnforceHostLocale),
                subtitle: Text(
                  t.toggleEnforceHostLocaleSubtitle,
                  style: const TextStyle(fontSize: 12, color: Colors.white54),
                ),
                value: _enforceHostLocale,
                onChanged: (v) => setState(() => _enforceHostLocale = v),
              ),
              const SizedBox(height: 8),
              PrimaryButton(
                label: creating ? t.buttonCreating : t.buttonCreateRoom,
                onPressed: creating ? null : _create,
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
