// This test intentionally targets a smoke path that does NOT spin up
// the gate stack — MasqueApp requires an async main() and platform
// channels (Firebase, secure storage, etc.) that are not backed on
// the Flutter test binding.

import 'package:flutter_test/flutter_test.dart';

import 'package:joker_hat/core/app_colors.dart';

void main() {
  test('AppColors palette resolves to visible colors', () {
    expect(AppColors.deepPurple.a, 1.0);
    expect(AppColors.gold.r, greaterThan(0.9));
  });
}
