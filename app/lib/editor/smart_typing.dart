import 'package:flutter/widgets.dart';

import '../bridge/generated/api/document.dart';
import 'fountain_elements.dart';

TextEditingValue? smartEnter(
  TextEditingValue value,
  List<FountainElement> elements,
) {
  final TextSelection selection = value.selection;
  if (!selection.isValid || !selection.isCollapsed) {
    return null;
  }
  final String text = value.text;
  int caret = selection.baseOffset;
  if (_closesParenthetical(text, caret)) {
    caret++;
  } else if (!_atLineEnd(text, caret)) {
    return null;
  }
  final int lineStart = _lineStart(text, caret);
  final String line = text.substring(lineStart, caret);
  if (line.trim().isEmpty || text.startsWith('\n\n', caret)) {
    return null;
  }
  final ElementType? kind = _kindAt(elements, caret - 1);
  final bool uppercase =
      kind == ElementType.sceneHeading || kind == ElementType.transition;
  final String? breaks = switch (kind) {
    ElementType.sceneHeading ||
    ElementType.transition ||
    ElementType.dialogue => '\n\n',
    ElementType.parenthetical => '\n',
    ElementType.action => line == line.toUpperCase() ? null : '\n\n',
    _ => null,
  };
  if (breaks == null) {
    return null;
  }
  final String finished = uppercase ? line.toUpperCase() : line;
  return TextEditingValue(
    text: text.replaceRange(lineStart, caret, '$finished$breaks'),
    selection: TextSelection.collapsed(
      offset: lineStart + finished.length + breaks.length,
    ),
  );
}

TextEditingValue? openParenthetical(
  TextEditingValue value,
  List<FountainElement> elements,
) {
  final TextSelection selection = value.selection;
  if (!selection.isValid || !selection.isCollapsed) {
    return null;
  }
  final String text = value.text;
  final int caret = selection.baseOffset;
  if (caret < 2 ||
      !_atLineEnd(text, caret) ||
      _lineStart(text, caret) != caret) {
    return null;
  }
  final int previousStart = _lineStart(text, caret - 1);
  final String previous = text.substring(previousStart, caret - 1);
  if (previous.trim().isEmpty) {
    return null;
  }
  final ElementType? kind = _kindAt(elements, caret - 2);
  final bool cue =
      kind == ElementType.character ||
      (kind == ElementType.action &&
          previous == previous.toUpperCase() &&
          (previousStart < 2 || text[previousStart - 2] == '\n'));
  if (!cue &&
      kind != ElementType.dialogue &&
      kind != ElementType.parenthetical) {
    return null;
  }
  return TextEditingValue(
    text: text.replaceRange(caret, caret, '()'),
    selection: TextSelection.collapsed(offset: caret + 1),
  );
}

bool _atLineEnd(String text, int caret) {
  return caret == text.length || text[caret] == '\n';
}

bool _closesParenthetical(String text, int caret) {
  return caret < text.length &&
      text[caret] == ')' &&
      _atLineEnd(text, caret + 1) &&
      text.substring(_lineStart(text, caret), caret).startsWith('(');
}

int _lineStart(String text, int caret) {
  return caret == 0 ? 0 : text.lastIndexOf('\n', caret - 1) + 1;
}

ElementType? _kindAt(List<FountainElement> elements, int offset) {
  for (final FountainElement element in elements) {
    if (element.start <= offset && offset < element.end) {
      return element.kind;
    }
  }
  return null;
}
