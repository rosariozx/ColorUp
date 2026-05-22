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
  CurrencySymbol currency = CurrencySymbol.dollar;
  String? error;
  bool creating = false;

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
        chipsPerUnit: int.parse(chipsPerUnit.text),
        currencySymbol: currency,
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
              Text(t.fieldCurrency, style: const TextStyle(fontSize: 12, color: Colors.white54)),
              const SizedBox(height: 4),
              DropdownButtonFormField<CurrencySymbol>(
                initialValue: currency,
                items: CurrencySymbol.values
                    .map((c) => DropdownMenuItem(value: c, child: Text(c.glyph)))
                    .toList(),
                onChanged: (v) => setState(() => currency = v!),
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
              const SizedBox(height: 20),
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
