import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mauna_ranga/editor/editor_controller.dart';
import 'package:mauna_ranga/editor/smart_typing.dart';

import 'rust_library.dart';

Future<String?> after(
  String source,
  TextEditingValue? Function(EditorController) action, {
  int? caret,
}) async {
  final EditorController editor = EditorController();
  await editor.load(source);
  editor.text.selection = TextSelection.collapsed(
    offset: caret ?? source.length,
  );
  final TextEditingValue? next = action(editor);
  editor.dispose();
  return next?.text.replaceRange(
    next.selection.baseOffset,
    next.selection.baseOffset,
    '|',
  );
}

Future<String?> enter(String source, {int? caret}) {
  return after(
    source,
    (EditorController editor) =>
        smartEnter(editor.text.value, editor.text.elements),
    caret: caret,
  );
}

Future<String?> tab(String source) {
  return after(
    source,
    (EditorController editor) =>
        openParenthetical(editor.text.value, editor.text.elements),
  );
}

void main() {
  setUpAll(initRustLibrary);

  test('Enter capitalizes a scene heading and leaves a blank line', () async {
    expect(await enter('int. house - day'), 'INT. HOUSE - DAY\n\n|');
  });

  test('Enter ends dialogue and action with a blank line', () async {
    expect(await enter('ANNA\nHello.'), 'ANNA\nHello.\n\n|');
    expect(await enter('She waits.'), 'She waits.\n\n|');
    expect(await enter('АННА\nПривет.'), 'АННА\nПривет.\n\n|');
  });

  test('Enter stays plain after a name and in the middle of a line', () async {
    expect(await enter('ANNA'), isNull);
    expect(await enter('She waits.', caret: 3), isNull);
    expect(await enter('She waits.\n\nThen.', caret: 10), isNull);
    expect(await enter(''), isNull);
  });

  test('Enter leaves a parenthetical from inside the bracket', () async {
    expect(await enter('ANNA\n(softly)', caret: 12), 'ANNA\n(softly)\n|');
  });

  test('Tab adds a parenthetical only inside a dialogue block', () async {
    expect(await tab('ANNA\n'), 'ANNA\n(|)');
    expect(await tab('ANNA\nHello.\n'), 'ANNA\nHello.\n(|)');
    expect(await tab('She waits.\n'), isNull);
    expect(await tab('ANNA\nHello.\n\n'), isNull);
  });
}
