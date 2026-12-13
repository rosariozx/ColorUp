import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The web view behind the in-app scoreboard viewer, behind an interface so
/// tests never construct a real platform web view.
abstract class ScoreboardWebView {
  Widget build();
  Future<void> load(Uri uri);
}

/// Creates a [ScoreboardWebView]. [allowNavigation] decides each main-frame
/// navigation: true lets the view follow it, false prevents it.
typedef ScoreboardWebViewFactory = ScoreboardWebView Function({
  required ValueChanged<int> onProgress,
  required VoidCallback onError,
  required VoidCallback onPageFinished,
  required bool Function(Uri) allowNavigation,
});

/// Production [ScoreboardWebView] backed by `webview_flutter`.
class PlatformScoreboardWebView implements ScoreboardWebView {
  final WebViewController _controller;

  PlatformScoreboardWebView({
    required ValueChanged<int> onProgress,
    required VoidCallback onError,
    required VoidCallback onPageFinished,
    required bool Function(Uri) allowNavigation,
  }) : _controller = WebViewController() {
    _controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: onProgress,
        onPageFinished: (_) => onPageFinished(),
        onWebResourceError: (WebResourceError e) {
          // Sub-resource failures (an image, a font) don't break the page.
          if (e.isForMainFrame ?? true) onError();
        },
        onNavigationRequest: (NavigationRequest r) {
          if (!r.isMainFrame) return NavigationDecision.navigate;
          final Uri? uri = Uri.tryParse(r.url);
          return uri != null && allowNavigation(uri)
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
      ));
  }

  @override
  Widget build() => WebViewWidget(controller: _controller);

  @override
  Future<void> load(Uri uri) => _controller.loadRequest(uri);
}
