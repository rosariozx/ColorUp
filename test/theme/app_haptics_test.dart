import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_haptics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<MethodCall> calls = <MethodCall>[];
  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call);
      return null;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('select() triggers a selection-click haptic', () async {
    await AppHaptics.select();
    expect(calls.single.arguments, 'HapticFeedbackType.selectionClick');
  });

  test('commit() triggers a medium impact', () async {
    await AppHaptics.commit();
    expect(calls.single.arguments, 'HapticFeedbackType.mediumImpact');
  });

  test('success() fires two impacts', () async {
    await AppHaptics.success();
    expect(calls.length, 2);
  });

  test('warning() fires a medium then a light impact', () async {
    await AppHaptics.warning();
    expect(calls.length, 2);
    expect(calls.first.arguments, 'HapticFeedbackType.mediumImpact');
    expect(calls.last.arguments, 'HapticFeedbackType.lightImpact');
  });

  test('arrive() triggers a light impact', () async {
    await AppHaptics.arrive();
    expect(calls.single.arguments, 'HapticFeedbackType.lightImpact');
  });
}
