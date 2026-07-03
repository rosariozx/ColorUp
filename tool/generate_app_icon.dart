// One-off icon generator. Renders the real [ChipMark] brand widget to a
// 1024×1024 PNG master (accent chip on the Clean Slate light background — the
// Hub look). Run explicitly; it lives outside test/ so the normal suite skips it:
//
//   flutter test tool/generate_app_icon.dart
//
// Then resize the master into the iOS AppIcon slots + Android mipmaps with sips
// (see the accompanying shell steps). Re-run to regenerate the icon.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/widgets/chip_mark.dart';

// Supersample: render at 4× (4096²) so the vector edges are antialiased at
// high resolution, then downscale into each slot for razor-sharp icons.
const double _superscale = 4.0;
const String _outPath =
    '/Users/williamchen/Documents/GitHub/ColorUp/build/colorup_icon_master.png';

void main() {
  testWidgets('generate 1024 app icon master', (tester) async {
    const Color bg = Color(0xFFFAFBFD); // Clean Slate light background
    const Color accent = Color(0xFF5B5BD6); // accent (light)
    final Color rimAlt = Color.lerp(accent, bg, 0.55)!;

    tester.view.physicalSize = const Size(1024, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Container(
          width: 1024,
          height: 1024,
          color: bg,
          alignment: Alignment.center,
          // ~74% of the canvas — bold but clear of the mask edge. A solid
          // accent rim is stacked over the chip so the perimeter reads as one
          // crisp circle (the pale alt-wedges otherwise vanish against the
          // near-white background, making the edge look broken).
          child: SizedBox(
            width: 760,
            height: 760,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                ChipMark(
                  size: 760,
                  rimColor: accent,
                  rimAltColor: rimAlt,
                  faceColor: accent,
                  cutColor: bg,
                ),
                Container(
                  width: 760,
                  height: 760,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: accent, width: 18),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      final RenderRepaintBoundary boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final ui.Image image = await boundary.toImage(pixelRatio: _superscale);
      final ByteData? data =
          await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final File out = File(_outPath);
      out.parent.createSync(recursive: true);
      out.writeAsBytesSync(data!.buffer.asUint8List());
    });

    expect(File(_outPath).existsSync(), isTrue);
    // ignore: avoid_print
    print('WROTE $_outPath');
  });
}
