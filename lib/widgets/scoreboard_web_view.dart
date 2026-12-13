import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The web view behind the in-app scoreboard viewer, behind an interface so
/// tests never construct a real platform web view.
abstract class ScoreboardWebView {
  Widget build();
  Future<void> load(Uri uri);
}

/// Creates a [ScoreboardWebView].
///
/// [onError] reports a failed main-frame load and [onPageFinished] a
/// finished one (each with its URL when known);
/// [onHttpError] reports an HTTP error status for a request (any frame or
/// resource; the screen decides whether it is the page it loaded).
/// [allowNavigation] decides each navigation: true lets the view follow it,
/// false prevents it.
typedef ScoreboardWebViewFactory = ScoreboardWebView Function({
  required ValueChanged<int> onProgress,
  required ValueChanged<Uri?> onError,
  required void Function(Uri? url, int statusCode) onHttpError,
  required ValueChanged<Uri?> onPageFinished,
  required bool Function(Uri uri, bool isMainFrame) allowNavigation,
});

/// Production [ScoreboardWebView] backed by `webview_flutter`.
class PlatformScoreboardWebView implements ScoreboardWebView {
  final WebViewController _controller;

  PlatformScoreboardWebView({
    required ValueChanged<int> onProgress,
    required ValueChanged<Uri?> onError,
    required void Function(Uri? url, int statusCode) onHttpError,
    required ValueChanged<Uri?> onPageFinished,
    required bool Function(Uri uri, bool isMainFrame) allowNavigation,
  }) : _controller = WebViewController() {
    _controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: onProgress,
        onPageFinished: (String url) => onPageFinished(_uriOrNull(url)),
        onWebResourceError: (WebResourceError e) {
          // Sub-resource failures (an image, a font) don't break the page.
          if (!(e.isForMainFrame ?? true) || _isInterruption(e)) return;
          onError(_uriOrNull(e.url));
        },
        onHttpError: (HttpResponseError e) => onHttpError(
            e.request?.uri ?? e.response?.uri, e.response?.statusCode ?? 0),
        onNavigationRequest: (NavigationRequest r) {
          final Uri? uri = Uri.tryParse(r.url);
          return uri != null && allowNavigation(uri, r.isMainFrame)
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
      ));
  }

  /// Not failures: iOS reports NSURLErrorCancelled (-999) when a new
  /// navigation replaces one in progress (Refresh or a link tapped mid-load),
  /// and WebKit 102 ("frame load interrupted") when a navigation is
  /// prevented by policy. Android error codes are small negatives, so these
  /// codes never collide with a real Android failure.
  static bool _isInterruption(WebResourceError e) =>
      e.errorCode == -999 || e.errorCode == 102;

  /// iOS reports '' when the web view has no URL; treat that as unknown.
  static Uri? _uriOrNull(String? url) =>
      url == null || url.isEmpty ? null : Uri.tryParse(url);

  @override
  Widget build() => WebViewWidget(controller: _controller);

  @override
  Future<void> load(Uri uri) => _controller.loadRequest(uri);
}
