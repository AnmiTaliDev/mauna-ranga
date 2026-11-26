import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mauna/mauna.dart';

import '../bridge/generated/api/document.dart';
import 'fountain_elements.dart';

const double matchOpacity = 0.25;

class FountainTextController extends MaunaTextController {
  FountainTextController({super.text});

  List<FountainElement> elements = <FountainElement>[];

  List<TextRange> _matches = <TextRange>[];

  set matches(List<TextRange> value) {
    if (listEquals(value, _matches)) {
      return;
    }
    _matches = value;
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final bool composing =
        withComposing &&
        value.isComposingRangeValid &&
        !value.composing.isCollapsed;
    if (composing) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final MaunaThemeData theme = MaunaThemeData.of(context);
    final TextStyle base = style ?? theme.docStyle;
    final List<_Piece> pieces = <_Piece>[];
    int cursor = 0;
    for (final FountainElement element in elements) {
      final int start = math.min(element.start, text.length);
      final int end = math.min(element.end, text.length);
      if (start < cursor) {
        continue;
      }
      if (start > cursor) {
        pieces.add(_Piece(cursor, start, base));
      }
      _addElement(
        pieces,
        element,
        start,
        end,
        _elementStyle(theme, base, element.kind),
        theme,
      );
      cursor = end;
    }
    if (cursor < text.length) {
      pieces.add(_Piece(cursor, text.length, base));
    }
    return TextSpan(
      style: base,
      children: _withSelection(_withMatches(pieces, theme), theme.textOnAccent),
    );
  }

  List<_Piece> _withMatches(List<_Piece> pieces, MaunaThemeData theme) {
    if (_matches.isEmpty) {
      return pieces;
    }
    final TextSelection selection = value.selection;
    final Color other = theme.accent.withValues(alpha: matchOpacity);
    final List<_Piece> result = <_Piece>[];
    int next = 0;
    for (final _Piece piece in pieces) {
      int cursor = piece.start;
      while (next < _matches.length && _matches[next].start < piece.end) {
        final TextRange match = _matches[next];
        final int from = math.max(match.start, cursor);
        final int to = math.min(match.end, piece.end);
        if (from < to) {
          if (cursor < from) {
            result.add(_Piece(cursor, from, piece.style));
          }
          final bool current =
              match.start == selection.start && match.end == selection.end;
          result.add(
            _Piece(
              from,
              to,
              piece.style.copyWith(
                backgroundColor: current ? theme.accent : other,
              ),
            ),
          );
          cursor = to;
        }
        if (match.end > piece.end) {
          break;
        }
        next++;
      }
      if (cursor < piece.end) {
        result.add(_Piece(cursor, piece.end, piece.style));
      }
    }
    return result;
  }

  TextStyle _elementStyle(
    MaunaThemeData theme,
    TextStyle base,
    ElementType kind,
  ) {
    switch (kind) {
      case ElementType.sceneHeading:
        return base.copyWith(fontWeight: FontWeight.w700);
      case ElementType.section:
        return base.copyWith(
          fontWeight: FontWeight.w700,
          color: theme.textSecondary,
        );
      case ElementType.transition:
      case ElementType.synopsis:
      case ElementType.note:
      case ElementType.boneyard:
      case ElementType.pageBreak:
        return base.copyWith(color: theme.textSecondary);
      case ElementType.action:
      case ElementType.character:
      case ElementType.dialogue:
      case ElementType.parenthetical:
      case ElementType.centered:
      case ElementType.lyric:
        return base;
    }
  }

  void _addElement(
    List<_Piece> pieces,
    FountainElement element,
    int start,
    int end,
    TextStyle style,
    MaunaThemeData theme,
  ) {
    final List<int> cuts = <int>[start, end];
    for (final FountainSpan span in element.spans) {
      cuts
        ..add(span.start.clamp(start, end))
        ..add(span.end.clamp(start, end));
    }
    cuts.sort();
    for (int i = 0; i + 1 < cuts.length; i++) {
      final int from = cuts[i];
      final int to = cuts[i + 1];
      if (from == to) {
        continue;
      }
      TextStyle pieceStyle = style;
      for (final FountainSpan span in element.spans) {
        if (span.start > from || span.end < to) {
          continue;
        }
        pieceStyle = _applySpan(pieceStyle, span.style, theme);
      }
      pieces.add(_Piece(from, to, pieceStyle));
    }
  }

  TextStyle _applySpan(TextStyle style, SpanStyle span, MaunaThemeData theme) {
    switch (span) {
      case SpanStyle.bold:
        return style.copyWith(fontWeight: FontWeight.w700);
      case SpanStyle.italic:
        return style.copyWith(fontStyle: FontStyle.italic);
      case SpanStyle.underline:
        return style.copyWith(decoration: TextDecoration.underline);
      case SpanStyle.marker:
      case SpanStyle.note:
      case SpanStyle.boneyard:
        return style.copyWith(color: theme.textSecondary);
    }
  }

  List<TextSpan> _withSelection(List<_Piece> pieces, Color selected) {
    final TextSelection selection = value.selection;
    final bool hasSelection = selection.isValid && !selection.isCollapsed;
    final List<TextSpan> spans = <TextSpan>[];
    for (final _Piece piece in pieces) {
      if (!hasSelection ||
          piece.end <= selection.start ||
          piece.start >= selection.end) {
        spans.add(_span(piece.start, piece.end, piece.style));
        continue;
      }
      final int from = math.max(piece.start, selection.start);
      final int to = math.min(piece.end, selection.end);
      if (piece.start < from) {
        spans.add(_span(piece.start, from, piece.style));
      }
      spans.add(_span(from, to, piece.style.copyWith(color: selected)));
      if (to < piece.end) {
        spans.add(_span(to, piece.end, piece.style));
      }
    }
    return spans;
  }

  TextSpan _span(int start, int end, TextStyle style) {
    return TextSpan(text: text.substring(start, end), style: style);
  }
}

class _Piece {
  const _Piece(this.start, this.end, this.style);

  final int start;
  final int end;
  final TextStyle style;
}
