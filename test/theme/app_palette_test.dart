import 'package:flutter_test/flutter_test.dart';
import 'package:colorup/theme/app_colors.dart';
import 'package:colorup/theme/app_palette.dart';

void main() {
  test('lerp interpolates and copyWith overrides', () {
    const a = AppPalette(
      win: AppColors.winLight,
      loss: AppColors.lossLight,
      muted: AppColors.mutedLight,
      border: AppColors.borderLight,
      surfaceAlt: AppColors.surfaceAltLight,
    );
    final same = a.lerp(a, 0.5);
    expect(same.win, AppColors.winLight);
    expect(a.copyWith(win: AppColors.winDark).win, AppColors.winDark);
  });
}
