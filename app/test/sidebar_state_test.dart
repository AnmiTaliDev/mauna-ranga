import 'package:flutter_test/flutter_test.dart';
import 'package:mauna_ranga/focus/focus_mode_controller.dart';
import 'package:mauna_ranga/settings/app_settings.dart';

void main() {
  test('the sidebar state is stored in settings', () {
    final AppSettings settings = AppSettings.fromJson(
      const AppSettings(sidebarOpen: false).toJson(),
    );
    expect(settings.sidebarOpen, isFalse);
    expect(
      FocusModeController(sidebarOpen: settings.sidebarOpen).sidebarCollapsed,
      isTrue,
    );
  });
}
