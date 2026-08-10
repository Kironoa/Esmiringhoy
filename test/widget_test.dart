import 'package:flutter_test/flutter_test.dart';

import 'package:injellyacerorollipop/core/theme/app_theme.dart';

void main() {
  test('light theme uses material 3', () {
    final theme = AppTheme.light();
    expect(theme.useMaterial3, isTrue);
  });

  test('dark theme uses material 3', () {
    final theme = AppTheme.dark();
    expect(theme.useMaterial3, isTrue);
  });
}
