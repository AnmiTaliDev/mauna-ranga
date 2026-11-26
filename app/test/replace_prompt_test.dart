import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mauna_ranga/main.dart';
import 'package:mauna_ranga/settings/app_settings.dart';
import 'package:mauna_ranga/settings/settings_store.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'rust_library.dart';

class FakeOpenSelector extends FileSelectorPlatform
    with MockPlatformInterfaceMixin {
  FakeOpenSelector(this.path);

  final String path;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? confirmButtonText,
    String? initialDirectory,
  }) async => XFile(path);
}

Future<void> settle(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

String documentText(WidgetTester tester) {
  final EditableText document = tester.widget(find.byType(EditableText).first);
  return document.controller.text;
}

Future<void> editThenOpen(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1280, 800));
  final Directory dir = Directory.systemTemp.createTempSync('ranga_replace');
  addTearDown(() => dir.deleteSync(recursive: true));
  final File other = File('${dir.path}/other.fountain')
    ..writeAsStringSync('The other file.\n');
  FileSelectorPlatform.instance = FakeOpenSelector(other.path);
  await tester.pumpWidget(
    RangaApp(
      store: SettingsStore(File('${dir.path}/settings.json')),
      settings: const AppSettings(),
    ),
  );
  await settle(tester);
  await tester.enterText(find.byType(EditableText).first, 'My draft.');
  await settle(tester);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await settle(tester);
}

void main() {
  setUpAll(initRustLibrary);

  testWidgets('Cancel keeps the unsaved document', (WidgetTester tester) async {
    await editThenOpen(tester);
    expect(find.text('Unsaved changes'), findsWidgets);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(documentText(tester), 'My draft.');
  });

  testWidgets('Ctrl+N after Discard gives an empty document', (
    WidgetTester tester,
  ) async {
    await editThenOpen(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    await tester.tap(find.text('Discard'));
    await settle(tester);
    expect(documentText(tester), '');
  });

  testWidgets('Discard opens the chosen file', (WidgetTester tester) async {
    await editThenOpen(tester);
    await tester.tap(find.text('Discard'));
    await settle(tester);
    expect(documentText(tester), 'The other file.\n');
  });
}
