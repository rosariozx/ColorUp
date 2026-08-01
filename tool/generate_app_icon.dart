// One-off brand-asset generator. Renders the real [ChipMark] widget (the same
// vector used in-app) to PNG masters, supersampled at 4× so edges stay crisp
// at every size. Run explicitly; it lives outside test/ so the normal suite
// skips it:
//
//   flutter test tool/generate_app_icon.dart
//
// Outputs (all under build/):
//   colorup_icon_master.png  1024²·4× — accent chip + rim on Clean Slate bg
//                            (the app icon; downscale into the iOS/Android slots)
//   colorup_fg.png           chip + rim on TRANSPARENT, sized for the Android
//                            adaptive-icon safe zone (~62% of the canvas)
//   colorup_splash.png       chip + rim on TRANSPARENT, tight (~90%) — the
//                            launch-screen mark, centered over #FAFBFD
//
// Downstream: sips resizes the icon master into the slots; PIL flattens/lays
// out the store icon + feature graphic (see the accompanying shell steps).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/widgets/chip_mark.dart';

const double _superscale = 4.0;
const Color _bg = Color(0xFFFAFBFD); // Clean Slate light background
const Color _accent = Color(0xFF5B5BD6); // accent (light)
// Relative to the package root (the cwd when run via `flutter test`).
const String _dir = 'build';

// The brand chip with a solid accent rim so the perimeter reads as one crisp
// circle. [cut] is the colour of the open-ring "C" (matches whatever sits
// behind the chip); [chipSize] is the chip diameter within the [canvas] box.
Widget _chip({
  required double canvas,
  required double chipSize,
  required Color cut,
  Color? background,
}) {
  final Color rimAlt = Color.lerp(_accent, _bg, 0.55)!;
  return Container(
    width: canvas,
    height: canvas,
    color: background,
    alignment: Alignment.center,
    child: SizedBox(
      width: chipSize,
      height: chipSize,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          ChipMark(
            size: chipSize,
            rimColor: _accent,
            rimAltColor: rimAlt,
            faceColor: _accent,
            cutColor: cut,
          ),
          Container(
            width: chipSize,
            height: chipSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _accent, width: chipSize * 0.0237),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _capture(
  WidgetTester tester, {
  required double side,
  required Widget child,
  required String path,
}) async {
  tester.view.physicalSize = Size(side, side);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final GlobalKey key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key: key, child: child));
  await tester.pumpAndSettle();

  await tester.runAsync(() async {
    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: _superscale);
    final ByteData? data =
        await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final File out = File(path);
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(data!.buffer.asUint8List());
  });
  expect(File(path).existsSync(), isTrue);
}

void main() {
  testWidgets('icon master', (WidgetTester tester) async {
    await _capture(
      tester,
      side: 1024,
      // ~74% of the canvas — bold but clear of the squircle mask.
      child: _chip(canvas: 1024, chipSize: 760, cut: _bg, background: _bg),
      path: '$_dir/colorup_icon_master.png',
    );
  });

  testWidgets('adaptive foreground', (WidgetTester tester) async {
    await _capture(
      tester,
      side: 1024,
      // ~62% keeps the chip inside the adaptive-icon safe zone; transparent
      // outside so the launcher composites it over the background layer.
      child: _chip(canvas: 1024, chipSize: 640, cut: _bg),
      path: '$_dir/colorup_fg.png',
    );
  });

  testWidgets('splash mark', (WidgetTester tester) async {
    await _capture(
      tester,
      side: 1024,
      // Tight chip on transparent — the launch-screen mark, centered over the
      // Clean Slate background set by the storyboard / launch_background.
      child: _chip(canvas: 1024, chipSize: 920, cut: _bg),
      path: '$_dir/colorup_splash.png',
    );
  });
}
