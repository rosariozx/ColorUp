import 'package:colorup/widgets/scoreboard_web_view.dart';
import 'package:flutter/material.dart';

/// Stand-in for the platform web view: records loads and lets tests fire
/// the page callbacks and navigation requests.
class FakeScoreboardWebView implements ScoreboardWebView {
  final ValueChanged<int> onProgress;
  final ValueChanged<Uri?> onError;
  final void Function(Uri? url, int statusCode) onHttpError;
  final ValueChanged<Uri?> onPageFinished;
  final bool Function(Uri uri, bool isMainFrame) allowNavigation;
  final List<Uri> loads = <Uri>[];
  int backs = 0;

  @override
  final ValueNotifier<bool> canGoBack = ValueNotifier<bool>(false);

  @override
  Future<void> goBack() async => backs++;

  FakeScoreboardWebView({
    required this.onProgress,
    required this.onError,
    required this.onHttpError,
    required this.onPageFinished,
    required this.allowNavigation,
  });

  @override
  Widget build() =>
      const SizedBox.expand(key: ValueKey<String>('fake-webview'));

  @override
  Future<void> load(Uri uri) async => loads.add(uri);

  /// Simulates the page asking to navigate; true when the view may follow.
  bool navigate(String url, {bool mainFrame = true}) =>
      allowNavigation(Uri.parse(url), mainFrame);

  /// Fires page-finished for [url] (default: the last load).
  void finish([String? url]) =>
      onPageFinished(url == null ? loads.last : Uri.parse(url));

  /// Fires a main-frame load error for [url] (default: the last load).
  void fail([String? url]) =>
      onError(url == null ? loads.last : Uri.parse(url));
}

class FakeWebViews {
  final List<FakeScoreboardWebView> created = <FakeScoreboardWebView>[];
  FakeScoreboardWebView get last => created.last;

  ScoreboardWebView create({
    required ValueChanged<int> onProgress,
    required ValueChanged<Uri?> onError,
    required void Function(Uri? url, int statusCode) onHttpError,
    required ValueChanged<Uri?> onPageFinished,
    required bool Function(Uri uri, bool isMainFrame) allowNavigation,
  }) {
    final FakeScoreboardWebView v = FakeScoreboardWebView(
        onProgress: onProgress,
        onError: onError,
        onHttpError: onHttpError,
        onPageFinished: onPageFinished,
        allowNavigation: allowNavigation);
    created.add(v);
    return v;
  }
}
