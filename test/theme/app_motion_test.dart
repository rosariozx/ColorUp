import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_motion.dart';

void main() {
  testWidgets('of() returns zero duration when Reduce Motion is on',
      (tester) async {
    late Duration reduced;
    late Duration normal;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) {
          normal = AppMotion.of(context, AppMotion.base);
          return MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(builder: (c) {
              reduced = AppMotion.of(c, AppMotion.base);
              return const SizedBox();
            }),
          );
        },
      ),
    ));
    expect(normal, AppMotion.base);
    expect(reduced, Duration.zero);
  });

  test('duration tokens are ordered fast < base < slow', () {
    expect(AppMotion.fast < AppMotion.base, isTrue);
    expect(AppMotion.base < AppMotion.slow, isTrue);
  });
}
