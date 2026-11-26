import '../bridge/generated/api/document.dart';

const String outlineIndent = '\u00A0\u00A0';

List<String> sidebarTitles(List<OutlineEntry> outline) {
  final List<String> titles = <String>[];
  int section = 0;
  for (final OutlineEntry entry in outline) {
    final int depth;
    if (entry.level == 0) {
      depth = section;
    } else {
      section = entry.level;
      depth = entry.level - 1;
    }
    titles.add('${outlineIndent * depth}${entry.title}');
  }
  return titles;
}
