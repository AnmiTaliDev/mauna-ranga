import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mauna_ranga/editor/editor_controller.dart';

import 'rust_library.dart';

const Duration delay = Duration(milliseconds: 20);

void main() {
  setUpAll(initRustLibrary);

  late Directory dir;
  late File script;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('ranga_autosave');
    script = File('${dir.path}/story.fountain')..writeAsStringSync('Before.');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  Future<EditorController> opened({required bool autosave}) async {
    final EditorController editor = EditorController(autosaveDelay: delay)
      ..autosave = autosave;
    await editor.open(script.path);
    editor.text.text = 'After.';
    await Future<void>.delayed(delay * 10);
    return editor;
  }

  test('an edit is written to the open file', () async {
    final EditorController editor = await opened(autosave: true);
    expect(script.readAsStringSync(), 'After.');
    expect(editor.modified, isFalse);
    editor.dispose();
  });

  test('nothing is written while autosave is off', () async {
    final EditorController editor = await opened(autosave: false);
    expect(script.readAsStringSync(), 'Before.');
    expect(editor.modified, isTrue);
    editor.dispose();
  });

  test('a failed write is reported', () async {
    final EditorController editor = EditorController(autosaveDelay: delay)
      ..autosave = true;
    await editor.open(script.path);
    script.deleteSync();
    Directory(script.path).createSync();
    editor.text.text = 'After.';
    await Future<void>.delayed(delay * 10);
    expect(editor.autosaveError, isNotNull);
    expect(editor.modified, isTrue);
    editor.dispose();
  });
}
