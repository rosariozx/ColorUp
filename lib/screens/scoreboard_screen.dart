import 'dart:async';

import 'package:colorup/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../widgets/group_ui.dart';
import '../widgets/scoreboard_web_view.dart';

/// Thrown by a [ScoreboardScreen.loadUrl] when the address can't be had for
/// a reason other than connectivity; [message] replaces the error body.
class ScoreboardLoadFailure implements Exception {
  final String message;
  const ScoreboardLoadFailure(this.message);
}

enum _MenuAction { refresh, copyLink, openInBrowser }

/// Full-screen in-app viewer for a group scoreboard page.
///
/// [loadUrl] is called for the first load and again on Refresh / Try again
/// (owner-view links expire, so each call may fetch a fresh one); null means
/// the address couldn't be obtained (shown as a connection problem), a
/// [ScoreboardLoadFailure] carries its own explanation. [shareUrl] is the PUBLIC scoreboard
/// address used by Share, Copy and Open in browser — never the loaded URL.
class ScoreboardScreen extends ConsumerStatefulWidget {
  final String title;
  final Future<Uri?> Function() loadUrl;
  final String shareUrl;

  const ScoreboardScreen({
    super.key,
    required this.title,
    required this.loadUrl,
    required this.shareUrl,
  });

  @override
  ConsumerState<ScoreboardScreen> createState() => _ScoreboardScreenState();
}

class _ScoreboardScreenState extends ConsumerState<ScoreboardScreen> {
  late final ScoreboardWebView _view;

  /// The address last handed to the web view; its origin bounds navigation.
  Uri? _loaded;
  bool _loading = true;
  int _progress = 0;
  bool _error = false;

  /// Error body from a [ScoreboardLoadFailure]; null shows the offline text.
  String? _failure;

  /// Bumped per fetch so a slow, superseded [ScoreboardScreen.loadUrl]
  /// result is ignored.
  int _fetch = 0;

  @override
  void initState() {
    super.initState();
    _view = ref.read(scoreboardWebViewProvider)(
      onProgress: (int p) {
        if (mounted) setState(() => _progress = p);
      },
      onError: (Uri? url) {
        if (mounted && _isCurrentPage(url)) setState(() => _error = true);
      },
      onHttpError: (Uri? url, int status) {
        // iOS reports navigation responses only, without a URL: a null URL
        // counts as the current page. An expired all-time link answers
        // 401/403/410; Try again then fetches a fresh one. A 404 is the
        // server's own "doesn't exist or isn't public" page, so it shows.
        if (!mounted || !_isCurrentPage(url)) return;
        const Set<int> pageErrors = <int>{401, 403, 410};
        if (pageErrors.contains(status)) {
          // Refused, not offline: the link ran out (or the page went private).
          setState(() {
            _error = true;
            _failure = AppLocalizations.of(context).groupViewerExpired;
          });
        } else if (status >= 500) {
          setState(() => _error = true);
        }
      },
      onPageFinished: (Uri? url) {
        // A late finish from a superseded page must not hide the bar.
        if (mounted && _isCurrentPage(url)) setState(() => _loading = false);
      },
      allowNavigation: _allowNavigation,
    );
    _fetchAndLoad();
  }

  void _reload() {
    setState(() {
      _error = false;
      _failure = null;
      _loading = true;
      _progress = 0;
    });
    _fetchAndLoad();
  }

  Future<void> _fetchAndLoad() async {
    final int fetch = ++_fetch;
    Uri? url;
    String? failure;
    try {
      url = await widget.loadUrl();
    } on ScoreboardLoadFailure catch (e) {
      failure = e.message;
    } catch (_) {}
    if (!mounted || fetch != _fetch) return;
    if (url == null) {
      setState(() {
        _error = true;
        _failure = failure;
        _loading = false;
      });
      return;
    }
    _load(_withViewerParams(url));
  }

  void _load(Uri url) {
    if (!mounted) return;
    _loaded = url;
    setState(() {
      _error = false;
      _failure = null;
      _loading = true;
      _progress = 0;
    });
    _view.load(url).catchError((Object _) {
      if (mounted) setState(() => _error = true);
    });
  }

  /// Adds `app=1` (the server then hides its own title bar) and the app's
  /// `lang` when absent, keeping every existing query parameter.
  Uri _withViewerParams(Uri url) {
    final String lang =
        Localizations.localeOf(context).languageCode == 'zh' ? 'zh' : 'en';
    final Map<String, List<String>> q =
        Map<String, List<String>>.of(url.queryParametersAll);
    q['app'] = <String>['1'];
    q.putIfAbsent('lang', () => <String>[lang]);
    return url.replace(queryParameters: q);
  }

  bool _sameOrigin(Uri a, Uri b) =>
      a.scheme == b.scheme && a.host == b.host && a.port == b.port;

  /// Whether a callback about [url] concerns the page last loaded, so a late
  /// error from a superseded load (or another resource) is ignored. Unknown
  /// URLs count as the current page.
  bool _isCurrentPage(Uri? url) {
    final Uri? page = _loaded;
    if (url == null || page == null) return true;
    return _sameOrigin(url, page) && url.path == page.path;
  }

  bool _allowNavigation(Uri uri, bool isMainFrame) {
    if (!mounted) return false;
    final Uri? base = _loaded;
    if (!isMainFrame) {
      // Frames inside the page: same origin only, never opened elsewhere.
      return base != null && _sameOrigin(uri, base);
    }
    if (base == null || !_sameOrigin(uri, base)) {
      const Set<String> external = <String>{'http', 'https', 'mailto', 'tel'};
      if (external.contains(uri.scheme)) _openExternal(uri);
      return false;
    }
    if (uri.queryParameters['app'] != '1') {
      // Keep the in-app rendering on every page of the scoreboard.
      _load(_withViewerParams(uri));
      return false;
    }
    // Same-document (fragment-only) navigations get no page-finished on
    // iOS, so they must not start the progress bar.
    final bool sameDocument = base.removeFragment() == uri.removeFragment();
    _loaded = uri;
    if (!sameDocument) setState(() => _loading = true);
    return true;
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _openExternal(Uri uri) async {
    bool ok = false;
    try {
      ok = await ref.read(urlLauncherProvider)(uri);
    } catch (_) {}
    if (!ok && mounted) _toast(AppLocalizations.of(context).groupActionFailed);
  }

  Rect? _originOf(BuildContext ctx) {
    final RenderObject? box = ctx.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _onMenu(_MenuAction action) async {
    switch (action) {
      case _MenuAction.refresh:
        _reload();
      case _MenuAction.copyLink:
        final String copied = AppLocalizations.of(context).groupCopied;
        await Clipboard.setData(ClipboardData(text: widget.shareUrl));
        if (mounted) _toast(copied);
      case _MenuAction.openInBrowser:
        await _openExternal(Uri.parse(widget.shareUrl));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    // Back (app bar arrow, Android back, iOS edge swipe) steps back through
    // the scoreboard's pages first; it closes the viewer only from the root.
    return ValueListenableBuilder<bool>(
      valueListenable: _view.canGoBack,
      builder: (BuildContext context, bool webBack, Widget? child) =>
          PopScope<Object?>(
        canPop: !webBack,
        onPopInvokedWithResult: (bool didPop, Object? _) {
          if (!didPop) _view.goBack();
        },
        child: child!,
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: <Widget>[
            Builder(
              builder: (BuildContext ctx) => IconButton(
                key: const ValueKey<String>('viewer-share'),
                tooltip: t.groupShare,
                icon: const Icon(Icons.ios_share),
                onPressed: () => ref.read(textSharerProvider)(
                    widget.shareUrl, _originOf(ctx)),
              ),
            ),
            PopupMenuButton<_MenuAction>(
              key: const ValueKey<String>('viewer-menu'),
              onSelected: _onMenu,
              itemBuilder: (_) => <PopupMenuEntry<_MenuAction>>[
                PopupMenuItem<_MenuAction>(
                    value: _MenuAction.refresh,
                    child: Text(t.groupViewerRefresh)),
                PopupMenuItem<_MenuAction>(
                    value: _MenuAction.copyLink,
                    child: Text(t.groupViewerCopyLink)),
                PopupMenuItem<_MenuAction>(
                    value: _MenuAction.openInBrowser,
                    child: Text(t.groupViewerOpenInBrowser)),
              ],
            ),
          ],
        ),
        body: Stack(
          children: <Widget>[
            Positioned.fill(child: _view.build()),
            if (_error)
              Positioned.fill(
                child: ColoredBox(
                  color: theme.scaffoldBackgroundColor,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(t.groupViewerErrorTitle,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium),
                          const SizedBox(height: 6),
                          InfoText(_failure ?? t.groupViewerErrorBody),
                          const SizedBox(height: 16),
                          PillButton(
                            label: t.groupViewerRetry,
                            kind: PillKind.filled,
                            onPressed: _reload,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            else if (_loading)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                    value: _progress.clamp(5, 100) / 100, minHeight: 2),
              ),
          ],
        ),
      ),
    );
  }
}
