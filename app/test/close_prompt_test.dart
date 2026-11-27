import 'dart:io';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mauna_ranga/main.dart';
import 'package:mauna_ranga/recovery/recovery_store.dart';
import 'package:mauna_ranga/settings/app_settings.dart';
import 'package:mauna_ranga/settings/settings_store.dart';

import 'rust_library.dart';

Future<void> settle(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<Future<AppExitResponse>> requestClose(WidgetTester tester) async {
  final Future<AppExitResponse> response = tester.binding
      .handleRequestAppExit();
  await settle(tester);
  return response;
}

class Setup {
  Setup(this.dir, this.script, this.recovery);

  final Directory dir;
  final File script;
  final RecoveryStore recovery;
}

Future<Setup> start(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1280, 800));
  final Directory dir = Directory.systemTemp.createTempSync('ranga_close');
  addTearDown(() => dir.deleteSync(recursive: true));
  final File script = File('${dir.path}/story.fountain')
    ..writeAsStringSync('INT. ROOM - DAY\n\nText.\n');
  final RecoveryStore recovery = RecoveryStore(
    File('${dir.path}/recovery.json'),
  );
  await tester.pumpWidget(
    RangaApp(
      store: SettingsStore(File('${dir.path}/settings.json')),
      settings: const AppSettings(),
      initialPath: script.path,
      recovery: recovery,
    ),
  );
  await settle(tester);
  return Setup(dir, script, recovery);
}

Future<void> edit(WidgetTester tester) async {
  await tester.enterText(
    find.byType(EditableText).first,
    'INT. ROOM - DAY\n\nText changed.\n',
  );
  await settle(tester);
}

void main() {
  setUpAll(initRustLibrary);

  testWidgets('a clean document closes without a prompt', (
    WidgetTester tester,
  ) async {
    await start(tester);
    final Future<AppExitResponse> response = await requestClose(tester);
    expect(find.text('Unsaved changes'), findsNothing);
    expect(await response, AppExitResponse.exit);
  });

  testWidgets('Cancel keeps the window open', (WidgetTester tester) async {
    await start(tester);
    await edit(tester);
    final Future<AppExitResponse> response = await requestClose(tester);
    expect(find.text('Unsaved changes'), findsWidgets);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(await response, AppExitResponse.cancel);
    expect(find.text('Unsaved changes'), findsNothing);
  });

  testWidgets('Save writes the file and then closes', (
    WidgetTester tester,
  ) async {
    final Setup setup = await start(tester);
    await edit(tester);
    final Future<AppExitResponse> response = await requestClose(tester);
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(await response, AppExitResponse.exit);
    expect(
      setup.script.readAsStringSync(),
      'INT. ROOM - DAY\n\nText changed.\n',
    );
  });

  testWidgets('Discard closes and removes the recovery copy', (
    WidgetTester tester,
  ) async {
    final Setup setup = await start(tester);
    await edit(tester);
    await tester.runAsync(
      () => setup.recovery.write(setup.script.path, 'draft'),
    );
    final Future<AppExitResponse> response = await requestClose(tester);
    await tester.tap(find.text('Discard'));
    await settle(tester);
    expect(await response, AppExitResponse.exit);
    expect(setup.script.readAsStringSync(), 'INT. ROOM - DAY\n\nText.\n');
    expect(
      setup.dir.listSync().any((e) => e.path.endsWith('recovery.json')),
      isFalse,
    );
  });
}
