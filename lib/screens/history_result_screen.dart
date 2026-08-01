import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:colorup/l10n/app_localizations.dart';
import '../models/room.dart';
import '../providers/app_providers.dart';
import '../services/result_share.dart';
import '../widgets/language_picker_button.dart';
import '../widgets/primary_button.dart';
import '../widgets/result_body.dart';
import '../widgets/secondary_button.dart';

/// Read-only Result screen reached from History. Same body content as
/// HostResultScreen but minimal chrome: native back-arrow leading,
/// LanguagePickerButton only, single Share button footer.
class HistoryResultScreen extends ConsumerStatefulWidget {
  final String code;
  const HistoryResultScreen({super.key, required this.code});

  @override
  ConsumerState<HistoryResultScreen> createState() =>
      _HistoryResultScreenState();
}

class _HistoryResultScreenState extends ConsumerState<HistoryResultScreen> {
  Room? _room;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await ref.read(roomStoreProvider).loadSettledRooms();
    Room? hit;
    for (final r in all) {
      if (r.code == widget.code) {
        hit = r;
        break;
      }
    }
    if (!mounted) return;
    setState(() {
      _room = hit;
      _loading = false;
    });
  }

  void _shareImage() {
    if (_room == null) return;
    shareResultImage(context, _room!);
  }

  void _copyText() {
    if (_room == null) return;
    copyResultText(context, _room!);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const SizedBox.shrink(),
        actions: const <Widget>[LanguagePickerButton()],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _room == null
              ? Center(child: Text(t.errorNoActiveRoom))
              : SafeArea(
                  child: SingleChildScrollView(
                    child: Column(
                      children: <Widget>[
                        ResultBody(room: _room!),
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            children: <Widget>[
                              PrimaryButton(
                                label: t.buttonShareImage,
                                onPressed: _shareImage,
                              ),
                              const SizedBox(height: 10),
                              SecondaryButton(
                                label: t.buttonCopyAsText,
                                onPressed: _copyText,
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
