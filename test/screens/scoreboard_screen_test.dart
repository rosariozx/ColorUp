import 'dart:async';

import 'package:colorup/l10n/app_localizations.dart';
import 'package:colorup/providers/app_providers.dart';
import 'package:colorup/screens/scoreboard_screen.dart';
import 'package:colorup/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '_fake_scoreboard_web_view.dart';

const String _share = 'https://x.test/s/s?lang=en';
const String _fail = "That didn't work. Check your connection and try again.";

class _Env {
  final FakeWebViews views = FakeWebViews();
  final List<Uri> launched = <Uri>[];
  final List<String> shared = <String>[];
  bool launchOk = true;
  int loadCalls = 0;
  List<Uri?> urls;
  Completer<void>? gate;
  _Env(this.urls);

  Future<Uri?> loadUrl() async {
    if (gate != null) await gate!.future;
    final Uri? u = urls[loadCalls < urls.length ? loadCalls : urls.length - 1];
    loadCalls++;
    return u;
  }
}

Future<_Env> _pump(WidgetTester tester,
    {List<Uri?>? urls, Locale locale = const Locale('en')}) async {
  final _Env env = _Env(urls ?? <Uri?>[Uri.parse(_share)]);
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      scoreboardWebViewProvider.overrideWithValue(env.views.create),
      urlLauncherProvider.overrideWithValue((u) async {
        env.launched.add(u);
        return env.launchOk;
      }),
      textSharerProvider.overrideWithValue((text, _) async {
        env.shared.add(text);
      }),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ScoreboardScreen(
          title: 'Arrowfest', loadUrl: env.loadUrl, shareUrl: _share),
    ),
  ));
  await tester.pumpAndSettle();
  return env;
}

Future<void> _menu(WidgetTester tester, String item) async {
  await tester.tap(find.byKey(const ValueKey<String>('viewer-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('loads the url with app=1 and keeps lang; title shown',
      (tester) async {
    final env = await _pump(tester);
    expect(find.text('Arrowfest'), findsOneWidget);
    expect(env.views.last.loads.single.toString(),
        'https://x.test/s/s?lang=en&app=1');
  });

  testWidgets('adds lang from the app locale when the url has none',
      (tester) async {
    final env = await _pump(tester,
        urls: <Uri?>[Uri.parse('https://x.test/s/s/all?t=abc')],
        locale: const Locale('zh'));
    final Uri u = env.views.last.loads.single;
    expect(u.path, '/s/s/all');
    expect(u.queryParameters,
        <String, String>{'t': 'abc', 'app': '1', 'lang': 'zh'});
  });

  testWidgets('does not duplicate app=1 already present', (tester) async {
    final env = await _pump(tester,
        urls: <Uri?>[Uri.parse('https://x.test/s/s?app=1&lang=en')]);
    expect(env.views.last.loads.single.toString(),
        'https://x.test/s/s?app=1&lang=en');
  });

  testWidgets('progress bar while loading, gone when finished',
      (tester) async {
    final env = await _pump(tester);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    env.views.last.onProgress(50);
    await tester.pump();
    expect(
        tester
            .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator))
            .value,
        0.5);
    env.views.last.finish();
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('same-origin navigation stays; other hosts open externally',
      (tester) async {
    final env = await _pump(tester);
    final v = env.views.last;
    expect(v.navigate('https://x.test/s/s/p/ann?app=1&lang=en'), isTrue);
    expect(env.launched, isEmpty);
    expect(v.navigate('https://elsewhere.test/page'), isFalse);
    expect(v.navigate('http://x.test/s/s?app=1'), isFalse);
    expect(v.navigate('https://x.test:8443/s/s?app=1'), isFalse);
    await tester.pumpAndSettle();
    expect(env.launched.map((u) => u.toString()), <String>[
      'https://elsewhere.test/page',
      'http://x.test/s/s?app=1',
      'https://x.test:8443/s/s?app=1',
    ]);
  });

  testWidgets('same-origin link without app=1 is reloaded with it',
      (tester) async {
    final env = await _pump(tester);
    final v = env.views.last;
    expect(v.navigate('https://x.test/s/s/p/ann?lang=en'), isFalse);
    await tester.pumpAndSettle();
    expect(v.loads.last.toString(), 'https://x.test/s/s/p/ann?lang=en&app=1');
    expect(env.launched, isEmpty);
  });

  testWidgets('load error shows the error state; Try again reloads',
      (tester) async {
    final env = await _pump(tester);
    env.views.last.fail();
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load the scoreboard"), findsOneWidget);
    expect(find.text('Check your internet connection.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(env.loadCalls, 2);
    expect(env.views.last.loads.length, 2);
    expect(find.text("Couldn't load the scoreboard"), findsNothing);
  });

  testWidgets('loadUrl returning null shows the error state; retry recovers',
      (tester) async {
    final env =
        await _pump(tester, urls: <Uri?>[null, Uri.parse(_share)]);
    expect(find.text("Couldn't load the scoreboard"), findsOneWidget);
    expect(env.views.last.loads, isEmpty);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(env.views.last.loads.single.toString(),
        'https://x.test/s/s?lang=en&app=1');
    expect(find.text("Couldn't load the scoreboard"), findsNothing);
  });

  testWidgets('Share shares the public url, never the loaded url',
      (tester) async {
    final env = await _pump(tester,
        urls: <Uri?>[Uri.parse('https://x.test/s/s/all?t=abc')]);
    await tester.tap(find.byKey(const ValueKey<String>('viewer-share')));
    await tester.pumpAndSettle();
    expect(env.shared.single, _share);
  });

  testWidgets('Copy scoreboard link copies the public url', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await _pump(tester,
        urls: <Uri?>[Uri.parse('https://x.test/s/s/all?t=abc')]);
    await _menu(tester, 'Copy scoreboard link');
    expect(copied, _share);
    expect(find.text('Copied'), findsOneWidget);
  });

  testWidgets('Refresh re-calls loadUrl and loads the fresh url',
      (tester) async {
    final env = await _pump(tester, urls: <Uri?>[
      Uri.parse('https://x.test/s/s/all?t=one'),
      Uri.parse('https://x.test/s/s/all?t=two'),
    ]);
    await _menu(tester, 'Refresh');
    expect(env.loadCalls, 2);
    expect(env.views.last.loads.last.queryParameters['t'], 'two');
  });

  testWidgets('Open in browser launches the public url; failure toasts',
      (tester) async {
    final env = await _pump(tester);
    await _menu(tester, 'Open in browser');
    expect(env.launched.single.toString(), _share);
    expect(find.text(_fail), findsNothing);
    env.launchOk = false;
    await _menu(tester, 'Open in browser');
    expect(find.text(_fail), findsOneWidget);
  });

  testWidgets('zh strings', (tester) async {
    final env = await _pump(tester, urls: <Uri?>[null], locale: const Locale('zh'));
    expect(env.loadCalls, 1);
    expect(find.text('无法加载记分板'), findsOneWidget);
    expect(find.text('请检查网络连接。'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('viewer-menu')));
    await tester.pumpAndSettle();
    expect(find.text('刷新'), findsOneWidget);
    expect(find.text('复制记分板链接'), findsOneWidget);
    expect(find.text('在浏览器中打开'), findsOneWidget);
  });

  testWidgets('a late error from a superseded load is ignored',
      (tester) async {
    final env = await _pump(tester);
    final v = env.views.last;
    final String first = v.loads.single.toString();
    // A chip tapped mid-load starts a newer navigation.
    expect(v.navigate('https://x.test/s/s/p/ann?lang=en&app=1'), isTrue);
    v.fail(first);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load the scoreboard"), findsNothing);
    v.finish('https://x.test/s/s/p/ann?lang=en&app=1');
    v.fail(first);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load the scoreboard"), findsNothing);
    // An error for the current page still shows.
    v.fail('https://x.test/s/s/p/ann?lang=en&app=1');
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load the scoreboard"), findsOneWidget);
  });

  testWidgets('Refresh clears an error raised while the url was fetched',
      (tester) async {
    final env = await _pump(tester);
    final v = env.views.last;
    env.gate = Completer<void>();
    await _menu(tester, 'Refresh');
    // The page being replaced reports a failure while loadUrl is pending.
    v.fail();
    await tester.pump();
    expect(find.text("Couldn't load the scoreboard"), findsOneWidget);
    env.gate!.complete();
    await tester.pumpAndSettle();
    expect(v.loads.length, 2);
    expect(find.text("Couldn't load the scoreboard"), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('HTTP 4xx/5xx on the page shows the error; others ignored',
      (tester) async {
    final env = await _pump(tester, urls: <Uri?>[
      Uri.parse('https://x.test/s/s/all?t=old'),
      Uri.parse('https://x.test/s/s/all?t=new'),
    ]);
    final v = env.views.last;
    v.onHttpError(Uri.parse('https://x.test/favicon.ico'), 404);
    v.onHttpError(Uri.parse('https://x.test/s/s/all?t=old'), 304);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load the scoreboard"), findsNothing);
    // Expired link: a chip tap answers 403.
    expect(v.navigate('https://x.test/s/s/all?t=old&app=1&season=m3'), isTrue);
    v.onHttpError(Uri.parse('https://x.test/s/s/all?t=old&app=1&season=m3'), 403);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load the scoreboard"), findsOneWidget);
    // Not a connection problem: say the link ran out, not "check your internet".
    expect(find.text('Check your internet connection.'), findsNothing);
    expect(find.text('This link has expired. Tap Try again for a fresh one.'),
        findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(env.loadCalls, 2);
    expect(v.loads.last.queryParameters['t'], 'new');
    expect(find.text("Couldn't load the scoreboard"), findsNothing);
    // A 404 is the server's own "doesn't exist or isn't public" page: show it.
    v.onHttpError(v.loads.last, 404);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load the scoreboard"), findsNothing);
    for (final int status in <int>[401, 403, 410, 502]) {
      v.onHttpError(v.loads.last, status);
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load the scoreboard"), findsOneWidget,
          reason: '$status');
      expect(find.text('Check your internet connection.'),
          status >= 500 ? findsOneWidget : findsNothing,
          reason: '$status');
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('frames: same origin allowed, other hosts blocked silently',
      (tester) async {
    final env = await _pump(tester);
    final v = env.views.last;
    expect(v.navigate('https://x.test/embed', mainFrame: false), isTrue);
    expect(v.navigate('https://ads.test/frame', mainFrame: false), isFalse);
    await tester.pumpAndSettle();
    expect(env.launched, isEmpty);
    expect(v.loads.length, 1);
  });

  testWidgets('HTTP error without a URL (iOS) counts as the current page',
      (tester) async {
    final env = await _pump(tester);
    env.views.last.onHttpError(null, 500);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load the scoreboard"), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    env.views.last.onHttpError(null, 200);
    env.views.last.onHttpError(null, 302);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load the scoreboard"), findsNothing);
  });

  testWidgets('a late finish from a superseded page keeps the progress bar',
      (tester) async {
    final env = await _pump(tester);
    final v = env.views.last;
    final String first = v.loads.single.toString();
    expect(v.navigate('https://x.test/s/s/p/ann?lang=en&app=1'), isTrue);
    v.finish(first);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    v.finish('https://x.test/s/s/p/ann?lang=en&app=1');
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('callbacks after the viewer is closed do nothing',
      (tester) async {
    final env = await _pump(tester);
    final v = env.views.last;
    await tester.pumpWidget(const SizedBox());
    expect(v.navigate('https://x.test/s/s/p/ann?lang=en'), isFalse);
    expect(v.navigate('https://x.test/s/s/p/ann?lang=en&app=1'), isFalse);
    expect(v.navigate('https://elsewhere.test/'), isFalse);
    v.finish();
    v.fail();
    v.onProgress(40);
    v.onHttpError(null, 500);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(v.loads.length, 1);
    expect(env.launched, isEmpty);
  });

  testWidgets('fragment-only navigation does not start the progress bar',
      (tester) async {
    final env = await _pump(tester);
    final v = env.views.last;
    v.finish();
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(v.navigate('https://x.test/s/s?lang=en&app=1#season-m3'), isTrue);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(v.navigate('https://x.test/s/s?lang=en&app=1#top'), isTrue);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    // A real page change still shows it.
    expect(v.navigate('https://x.test/s/s/p/ann?lang=en&app=1'), isTrue);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('a ScoreboardLoadFailure shows its own message', (tester) async {
    final FakeWebViews views = FakeWebViews();
    int calls = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        scoreboardWebViewProvider.overrideWithValue(views.create),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ScoreboardScreen(
            title: 'All-time',
            loadUrl: () async {
              calls++;
              if (calls == 1) throw const ScoreboardLoadFailure('Nope.');
              return null;
            },
            shareUrl: _share),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Nope.'), findsOneWidget);
    expect(find.text('Check your internet connection.'), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Nope.'), findsNothing);
    expect(find.text('Check your internet connection.'), findsOneWidget);
  });

  testWidgets(
      'back steps through the scoreboard pages first, closes only at the root',
      (tester) async {
    final _Env env = _Env(<Uri?>[Uri.parse(_share)]);
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        scoreboardWebViewProvider.overrideWithValue(env.views.create),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => Navigator.of(ctx).push(MaterialPageRoute<void>(
                builder: (_) => ScoreboardScreen(
                    title: 'Arrowfest',
                    loadUrl: env.loadUrl,
                    shareUrl: _share))),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final view = env.views.last;
    // On a player page (history to go back to): back goes back a page.
    view.canGoBack.value = true;
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(view.backs, 1);
    expect(find.text('Arrowfest'), findsOneWidget);
    // Back on the overview: back closes the viewer.
    view.canGoBack.value = false;
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(view.backs, 1);
    expect(find.text('open'), findsOneWidget);
  });
}
