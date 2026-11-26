import 'dart:math' as math;

import '../bridge/generated/api/document.dart';

class SceneMove {
  const SceneMove(this.text, this.caret);

  final String text;

  final int caret;
}

SceneMove? moveScene(
  String text,
  List<OutlineEntry> outline,
  int index,
  int direction,
) {
  return moveSceneTo(text, outline, index, index + direction);
}

bool canMoveScene(List<OutlineEntry> outline, int from, int to) {
  if (from == to ||
      from < 0 ||
      to < 0 ||
      from >= outline.length ||
      to >= outline.length) {
    return false;
  }
  return outline
      .sublist(math.min(from, to), math.max(from, to) + 1)
      .every((OutlineEntry entry) => entry.level == 0);
}

SceneMove? moveSceneTo(
  String text,
  List<OutlineEntry> outline,
  int from,
  int to,
) {
  if (!canMoveScene(outline, from, to)) {
    return null;
  }
  final int first = math.min(from, to);
  final int last = math.max(from, to);
  final int start = outline[first].offset;
  final int end = last + 1 < outline.length
      ? outline[last + 1].offset
      : text.length;
  final List<String> bodies = <String>[];
  final List<String> trails = <String>[];
  for (int i = first; i <= last; i++) {
    final String block = text.substring(
      outline[i].offset,
      i == last ? end : outline[i + 1].offset,
    );
    final String body = _body(block);
    bodies.add(body);
    trails.add(block.substring(body.length));
  }
  bodies.insert(to - first, bodies.removeAt(from - first));
  final StringBuffer moved = StringBuffer();
  int caret = start;
  for (int i = 0; i < bodies.length; i++) {
    if (i == to - first) {
      caret = start + moved.length;
    }
    final bool inner = i + 1 < bodies.length;
    moved
      ..write(bodies[i])
      ..write(inner && trails[i].length < 2 ? '\n\n' : trails[i]);
  }
  return SceneMove(text.replaceRange(start, end, moved.toString()), caret);
}

String _body(String block) {
  int end = block.length;
  while (end > 0 && block.codeUnitAt(end - 1) == 0x0A) {
    end--;
  }
  return block.substring(0, end);
}
