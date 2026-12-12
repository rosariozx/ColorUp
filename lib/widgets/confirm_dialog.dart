import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// A cancel/confirm dialog for destructive actions. True when confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  String? body,
  required String confirmLabel,
}) async {
  final AppLocalizations t = AppLocalizations.of(context);
  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: <Widget>[
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t.groupCancel)),
        TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel)),
      ],
    ),
  );
  return ok ?? false;
}
