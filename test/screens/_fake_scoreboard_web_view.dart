import 'package:colorup/widgets/scoreboard_web_view.dart';
import 'package:flutter/material.dart';

/// Stand-in for the platform web view: records loads and lets tests fire
/// the page callbacks and navigation requests.
class FakeScoreboardWebView implements ScoreboardWebView {
  final ValueChanged<int> onProgress;
  final VoidCallback onError;
  final VoidCallback onPageFinished;
  final bool Function(Uri) allowNavigation;
  final List<Uri> loads = <Uri>[];

  FakeScoreboardWebView({
    required this.onProgress,
    required this.onError,
    required this.onPageFinished,
    required this.allowNavigation,
  });

  @override
  Widget build() => const SizedBox.expand(key: ValueKey<String>('fake-webview'));

  @override
  Future<void> load(Uri uri) async => loads.add(uri);

  /// Simulates the page asking to navigate; true when the view may follow.
  bool navigate(String url) => allowNavigation(Uri.parse(url));
}

class FakeWebViews {
  final List<FakeScoreboardWebView> created = <FakeScoreboardWebView>[];
  FakeScoreboardWebView get last => created.last;

  ScoreboardWebView create({
    required ValueChanged<int> onProgress,
    required VoidCallback onError,
    required VoidCallback onPageFinished,
    required bool Function(Uri) allowNavigation,
  }) {
    final FakeScoreboardWebView v = FakeScoreboardWebView(
        onProgress: onProgress,
        onError: onError,
        onPageFinished: onPageFinished,
        allowNavigation: allowNavigation);
    created.add(v);
    return v;
  }
}
