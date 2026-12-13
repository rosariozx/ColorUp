import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../services/group_api.dart';
import '../../theme/app_palette.dart';
import '../../widgets/group_ui.dart';

/// Helpers shared by the owner tools menu and its pages. The owner key is
/// never shown, copied or shared from any of them.

typedef OwnerJson = Map<String, Object?>;

/// The maps inside a JSON list; anything else is dropped.
List<OwnerJson> ownerList(Object? v) => v is List
    ? <OwnerJson>[
        for (final Object? e in v)
          if (e is Map) e.cast<String, Object?>(),
      ]
    : <OwnerJson>[];

/// Player names of a game: entries are either `{name: ..}` maps or strings.
String ownerNames(Object? players) => players is List
    ? players.map((p) => p is Map ? '${p['name']}' : '$p').join(', ')
    : '';

/// `yyyy-mm-dd`.
String ownerDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Manual (owner-created) seasons; calendar-year seasons are excluded.
List<OwnerJson> manualSeasons(List<OwnerJson> seasons) =>
    seasons.where((s) => '${s['id']}'.startsWith('m')).toList();

/// Owner API access, failure toasts and the action runner for an owner page.
/// The page implements [reload]; actions call [runOwnerAction].
mixin OwnerPage<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  late final GroupApi? ownerApi = GroupApi.forSettings(
      ref.read(httpClientProvider), ref.read(groupSettingsProvider));

  /// Reloads the page's data after a successful action.
  Future<void> reload();

  void showToast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  void showActionFailed() =>
      showToast(AppLocalizations.of(context).groupActionFailed);

  /// Runs [call] without side effects; a thrown error counts as offline.
  Future<OwnerResult> callOwner(
      Future<OwnerResult> Function(GroupApi api) call) async {
    final GroupApi? api = ownerApi;
    if (api == null) return const OwnerResult(OwnerStatus.rejected);
    try {
      return await call(api);
    } catch (_) {
      return const OwnerResult(OwnerStatus.offline);
    }
  }

  /// Runs [call]; reloads on success, toasts on failure. True on success.
  Future<bool> runOwnerAction(
      Future<OwnerResult> Function(GroupApi api) call) async {
    final OwnerResult r = await callOwner(call);
    if (!mounted) return false;
    if (!r.ok) {
      showActionFailed();
      return false;
    }
    await reload();
    return true;
  }
}

/// "Couldn't load some group data" with a Retry pill (`retry-load`).
class OwnerLoadFailedBanner extends StatelessWidget {
  final VoidCallback onRetry;
  const OwnerLoadFailedBanner({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final AppPalette palette = Theme.of(context).extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Expanded(child: InfoText(t.groupLoadFailed, color: palette.loss)),
          const SizedBox(width: 8),
          PillButton(
            key: const ValueKey<String>('retry-load'),
            label: t.groupRetry,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

/// Scaffold for an owner page: app bar, a spinner until the first load,
/// then a padded list.
class OwnerPageScaffold extends StatelessWidget {
  final String title;
  final bool loading;
  final List<Widget> children;
  const OwnerPageScaffold({
    super.key,
    required this.title,
    required this.loading,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                children: children,
              ),
      ),
    );
  }
}
