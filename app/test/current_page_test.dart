import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mauna_ranga/editor/editor_controller.dart';

import 'rust_library.dart';

void main() {
  setUpAll(initRustLibrary);

  test('the current page follows the caret', () async {
    final EditorController editor = EditorController();
    final String source = 'A line of action.\n\n' * 80;
    await editor.load(source);
    await Future<void>.delayed(statsDelay * 4);
    expect(editor.currentPage(), 1);
    editor.text.selection = TextSelection.collapsed(offset: source.length);
    expect(editor.currentPage(), editor.pages);
    expect(editor.pages, greaterThan(1));
    editor.dispose();
  });
}
