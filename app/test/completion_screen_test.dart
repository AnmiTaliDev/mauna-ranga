import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mauna_ranga/main.dart';
import 'package:mauna_ranga/settings/app_settings.dart';
import 'package:mauna_ranga/settings/settings_store.dart';

import 'rust_library.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

void main() {
  setUpAll(initRustLibrary);

  testWidgets('the suggestion list follows arrows, Enter and Escape', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    final Directory dir = Directory.systemTemp.createTempSync('ranga_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.pumpWidget(
      RangaApp(
        store: SettingsStore(File('${dir.path}/settings.json')),
        settings: const AppSettings(),
      ),
    );
    await settle(tester);
    final Finder document = find.byType(EditableText).first;
    String text() => tester.widget<EditableText>(document).controller.text;

    await tester.enterText(document, 'STEEL\nHi.\n\nSTELLA\nHi.\n\nST');
    await settle(tester);
    expect(find.text('STELLA'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(text(), 'STEEL\nHi.\n\nSTELLA\nHi.\n\nSTELLA');
    expect(find.text('STELLA'), findsNothing);

    await tester.enterText(document, 'STEEL\nHi.\n\nSTE');
    await settle(tester);
    expect(find.text('STEEL'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.text('STEEL'), findsNothing);
  });

  testWidgets('Tab in the editor completes a character name', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    final Directory dir = Directory.systemTemp.createTempSync('ranga_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.pumpWidget(
      RangaApp(
        store: SettingsStore(File('${dir.path}/settings.json')),
        settings: const AppSettings(),
      ),
    );
    await settle(tester);

    await tester.enterText(
      find.byType(EditableText).first,
      'STEEL\nHello.\n\nST',
    );
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    final EditableText editable = tester.widget(
      find.byType(EditableText).first,
    );
    expect(editable.controller.text, 'STEEL\nHello.\n\nSTEEL');
  });
}
