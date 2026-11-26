import 'package:flutter_test/flutter_test.dart';
import 'package:mauna_ranga/bridge/generated/api/document.dart';
import 'package:mauna_ranga/editor/outline_titles.dart';

OutlineEntry entry(String title, int level) {
  return OutlineEntry(title: title, level: level, offset: 0);
}

void main() {
  test('sections and their scenes are indented by level', () {
    expect(
      sidebarTitles(<OutlineEntry>[
        entry('INT. A', 0),
        entry('Act one', 1),
        entry('INT. B', 0),
        entry('Sequence', 2),
        entry('INT. C', 0),
      ]),
      <String>[
        'INT. A',
        'Act one',
        '${outlineIndent}INT. B',
        '${outlineIndent}Sequence',
        '${outlineIndent * 2}INT. C',
      ],
    );
  });
}
