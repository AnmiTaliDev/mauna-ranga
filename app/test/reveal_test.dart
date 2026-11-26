import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mauna/mauna.dart';
import 'package:mauna_ranga/main.dart';
import 'package:mauna_ranga/settings/app_settings.dart';
import 'package:mauna_ranga/settings/settings_store.dart';

import 'rust_library.dart';

Future<void> settle(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(initRustLibrary);

  testWidgets('choosing a scene in the sidebar scrolls to it', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    final Directory dir = Directory.systemTemp.createTempSync('ranga_reveal');
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.pumpWidget(
      RangaApp(
        store: SettingsStore(File('${dir.path}/settings.json')),
        settings: const AppSettings(),
      ),
    );
    await settle(tester);
    final String filler = 'A line of action.\n\n' * 80;
    final EditableText document = tester.widget(
      find.byType(EditableText).first,
    );
    document.controller.value = TextEditingValue(
      text: 'INT. A - DAY\n\n${filler}INT. B - DAY\n\n$filler',
      selection: const TextSelection.collapsed(offset: 0),
    );
    await settle(tester);
    final ScrollableState scrollable = Scrollable.of(
      tester.element(find.byType(EditableText).first),
    );
    scrollable.position.jumpTo(0);
    await settle(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(MaunaSidebar),
        matching: find.text('INT. B - DAY'),
      ),
    );
    await settle(tester);
    expect(scrollable.position.pixels, greaterThan(500));
  });
}
