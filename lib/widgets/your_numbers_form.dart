import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../format.dart';
import '../models/room.dart';
import '../theme/app_palette.dart';
import '../widgets/primary_button.dart';
import '../widgets/stepper_field.dart';

/// The shared player-entry form (name + buy-ins + remaining chips + live net).
/// Used by the host's add-player and edit-player sheets. Owns its
/// edit state; reports via [onSubmit]. Pure UI — no providers.
class YourNumbersForm extends StatefulWidget {
  final String? initialName;
  final bool nameLocked;

  /// Names offered as chips above the name field; tapping one fills it.
  final List<String> nameSuggestions;

  /// Label of the name field; "Your name" when null.
  final String? nameLabel;
  final int initialBuyIns;
  final int? initialChips;
  final RoomConfig config;
  final int? softMaxChips;
  final String submitLabel;
  final String? errorText;
  final void Function(String name, int buyIns, int chips) onSubmit;

  /// Opt-in: called instead of [onSubmit] when the chips field is empty. Null
  /// means chips are required.
  final void Function(String name, int buyIns)? onSubmitWithoutChips;

  const YourNumbersForm({
    super.key,
    required this.config,
    required this.onSubmit,
    this.onSubmitWithoutChips,
    this.initialName,
    this.nameLocked = false,
    this.nameSuggestions = const <String>[],
    this.nameLabel,
    this.initialBuyIns = 1,
    this.initialChips,
    this.softMaxChips,
    this.submitLabel = 'Save',
    this.errorText,
  });

  @override
  State<YourNumbersForm> createState() => _YourNumbersFormState();
}

class _YourNumbersFormState extends State<YourNumbersForm> {
  late final TextEditingController _name;
  late final TextEditingController _chips;
  late int _buyIns;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initialName ?? '');
    _chips = TextEditingController(text: widget.initialChips?.toString() ?? '')
      ..addListener(_refresh);
    _buyIns = widget.initialBuyIns;
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _chips.dispose();
    super.dispose();
  }

  int? get _chipsValue => int.tryParse(_chips.text);

  double? get _net {
    final int? chips = _chipsValue;
    if (chips == null) return null;
    final int chipsIn = _buyIns * widget.config.startingAmount;
    return (chips - chipsIn) / widget.config.chipsPerUnit;
  }

  bool get _overMax =>
      widget.softMaxChips != null &&
      _chipsValue != null &&
      _chipsValue! > widget.softMaxChips!;

  void _fillName(String name) {
    _name.value = TextEditingValue(
      text: name,
      selection: TextSelection.collapsed(offset: name.length),
    );
  }

  void _submit() {
    final String name = _name.text.trim();
    final int? chips = _chipsValue;
    if (name.isEmpty) return;
    if (chips != null) {
      widget.onSubmit(name, _buyIns, chips);
    } else if (_chips.text.isEmpty) {
      widget.onSubmitWithoutChips?.call(name, _buyIns);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = theme.extension<AppPalette>()!;
    final double? net = _net;
    final bool isWin = (net ?? 0) >= 0;

    InputDecoration deco({String? suffix, bool locked = false, Widget? suffixIcon}) =>
        InputDecoration(
          filled: true,
          fillColor: locked ? palette.surfaceAlt : theme.colorScheme.surface,
          suffixText: suffix,
          suffixIcon: suffixIcon,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: palette.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: theme.colorScheme.primary, width: 1.5),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: palette.border),
          ),
        );

    Widget label(String text) => Text(
          text.toUpperCase(),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 10,
            letterSpacing: 1.0,
            fontWeight: FontWeight.w600,
            color: palette.muted,
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (widget.nameSuggestions.isNotEmpty && !widget.nameLocked) ...<Widget>[
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final String name in widget.nameSuggestions)
                ActionChip(
                  label: Text(name),
                  shape: const StadiumBorder(),
                  side: BorderSide(color: palette.border),
                  backgroundColor: palette.surfaceAlt,
                  labelStyle: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600),
                  onPressed: () => _fillName(name),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        label(widget.nameLabel ?? t.yourName),
        const SizedBox(height: 6),
        TextField(
          key: const Key('ynName'),
          controller: _name,
          enabled: !widget.nameLocked,
          decoration: deco(
            locked: widget.nameLocked,
            suffixIcon: widget.nameLocked
                ? Icon(Icons.lock_outline, size: 16, color: palette.muted)
                : null,
          ),
        ),
        const SizedBox(height: 14),
        label(t.buyInsLabel),
        StepperField(
          value: _buyIns,
          min: 0,
          max: 20,
          onChanged: (v) => setState(() => _buyIns = v),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(child: label(t.remainingChipsLabel)),
            InkWell(
              key: const Key('ynLostItAll'),
              onTap: () {
                _chips.text = '0'; // listener fires _refresh automatically
              },
              child: Text(
                t.lostItAllZero,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('ynChips'),
          controller: _chips,
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly
          ],
          style: const TextStyle(fontFamily: 'DMMono'),
          decoration: deco(suffix: t.chipsSuffix),
        ),
        if (_overMax)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              t.tooManyChipsWarn,
              style: TextStyle(fontSize: 11, color: palette.muted),
            ),
          ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: palette.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(t.labelNet,
                  style: TextStyle(color: palette.muted, fontSize: 12)),
              Text(
                net == null
                    ? '—'
                    : formatSigned(net, widget.config.currencySymbol),
                style: TextStyle(
                  fontFamily: 'DMMono',
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: net == null
                      ? palette.muted
                      : (isWin ? palette.win : palette.loss),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          key: const Key('ynSubmit'),
          label: widget.submitLabel,
          onPressed: _submit,
        ),
        if (widget.errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              widget.errorText!,
              style: TextStyle(fontSize: 13, color: palette.loss),
            ),
          ),
      ],
    );
  }
}
