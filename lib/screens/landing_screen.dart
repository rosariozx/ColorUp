import 'package:flutter/material.dart';
import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../providers/currency_provider.dart';
import '../services/create_room_inputs.dart';
import '../theme/app_palette.dart';
import '../widgets/app_card.dart';
import '../widgets/chip_mark.dart';
import '../widgets/currency_picker_button.dart';
import '../widgets/labeled_field.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/primary_button.dart';

class LandingScreen extends ConsumerStatefulWidget {
  const LandingScreen({super.key});
  @override
  ConsumerState<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends ConsumerState<LandingScreen> {
  late final TextEditingController _chips;
  late final TextEditingController _price;
  late bool _enforceHostLocale;

  String? _chipsError;
  String? _priceError;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    final defaults = ref.read(roomDefaultsProvider);
    _chips = TextEditingController(text: defaults.chipsPerBuyIn.toString())
      ..addListener(_onChanged);
    _price = TextEditingController(text: _trimPrice(defaults.buyInPrice))
      ..addListener(_onChanged);
    _enforceHostLocale = defaults.enforceHostLocale;
  }

  static String _trimPrice(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _chips.dispose();
    _price.dispose();
    super.dispose();
  }

  double? get _derivedRate {
    final int? chips = int.tryParse(_chips.text);
    final double? price = double.tryParse(_price.text);
    if (chips == null || price == null) return null;
    return deriveChipsPerUnit(chips, price);
  }

  Future<void> _onCurrencyPicked(CurrencySymbol? choice) async {
    await ref.read(currencyPreferenceProvider.notifier).set(choice);
  }

  Future<void> _create() async {
    final CurrencySymbol currency = ref.read(effectiveCurrencyProvider);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final int? chips = int.tryParse(_chips.text);
    final double? price = double.tryParse(_price.text);
    setState(() {
      _chipsError = (chips == null || chips <= 0) ? 'Enter a value greater than 0.' : null;
      _priceError = (price == null || price <= 0) ? 'Enter a value greater than 0.' : null;
    });
    if (_chipsError != null || _priceError != null) return;

    final double rate = deriveChipsPerUnit(chips!, price!)!;
    final String? hostLocale =
        _enforceHostLocale ? Localizations.localeOf(context).languageCode : null;
    setState(() => _creating = true);
    try {
      await ref.read(roomDefaultsProvider).save(
            chipsPerBuyIn: chips,
            buyInPrice: price,
            enforceHostLocale: _enforceHostLocale,
          );
      final repo = ref.read(roomRepositoryProvider);
      final code = await repo.createRoom(
        startingAmount: chips,
        chipsPerUnit: rate,
        currencySymbol: currency,
        hostLocale: hostLocale,
      );
      final server = ref.read(embeddedServerProvider);
      if (server.port == null) await server.start();
      ref.read(hostSessionProvider.notifier).setCode(code);
      if (mounted) context.go('/room');
    } catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Couldn\'t create the room: $e')), // TODO(i18n)
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final rate = _derivedRate;
    final CurrencySymbol effective = ref.watch(effectiveCurrencyProvider);

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: <Widget>[
          CurrencyPickerButton(onPicked: _onCurrencyPicked),
          const LanguagePickerButton(),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 8),
            Center(
              child: Column(
                children: [
                  ChipMark(
                    size: 58,
                    rimColor: theme.colorScheme.primary,
                    rimAltColor: Color.lerp(
                        theme.colorScheme.primary, theme.scaffoldBackgroundColor, 0.55)!,
                    faceColor: theme.colorScheme.primary,
                    cutColor: theme.scaffoldBackgroundColor,
                  ),
                  const SizedBox(height: 10),
                  Text(t.appTitle, style: theme.textTheme.displayMedium?.copyWith(fontSize: 28)),
                  const SizedBox(height: 2),
                  Text(t.landingSubtitle, style: TextStyle(color: palette.muted)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.createRoomHeader, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  AppField(
                    key: const Key('chipsPerBuyInField'),
                    label: t.fieldChipsPerBuyIn,
                    hint: 'What each player starts with.', // TODO(i18n)
                    suffix: 'chips',
                    controller: _chips,
                    numeric: true,
                    errorText: _chipsError,
                  ),
                  AppField(
                    key: const Key('buyInPriceField'),
                    label: 'Buy-in price', // TODO(i18n)
                    hint: 'What one buy-in costs.', // TODO(i18n)
                    prefix: effective.glyph,
                    controller: _price,
                    decimal: true,
                    errorText: _priceError,
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 2, bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: palette.surfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      rate == null
                          ? 'Enter chips and price to see the rate.' // TODO(i18n)
                          : 'Rate · ${formatRate(rate, effective)}',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.toggleEnforceHostLocale, style: theme.textTheme.bodyMedium),
                            Text(t.toggleEnforceHostLocaleSubtitle,
                                style: TextStyle(fontSize: 11, color: palette.muted)),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _enforceHostLocale,
                        onChanged: (v) => setState(() => _enforceHostLocale = v),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              key: const Key('createRoomButton'),
              label: _creating ? t.buttonCreating : t.buttonCreateRoom,
              onPressed: _creating ? null : _create,
            ),
          ],
        ),
      ),
    );
  }
}
