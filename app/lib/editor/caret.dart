import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

const double revealAlignment = 0.3;

EditableTextState? documentEditable(FocusNode focus) {
  return focus.context?.findAncestorStateOfType<EditableTextState>();
}

void keepCaretVisible(FocusNode focus) {
  WidgetsBinding.instance.addPostFrameCallback((Duration timeStamp) {
    final EditableTextState? editable = documentEditable(focus);
    if (editable != null && editable.mounted) {
      editable.bringIntoView(editable.textEditingValue.selection.extent);
    }
  });
  WidgetsBinding.instance.ensureVisualUpdate();
}

void revealCaret(FocusNode focus) {
  WidgetsBinding.instance.addPostFrameCallback((Duration timeStamp) {
    final EditableTextState? editable = documentEditable(focus);
    if (editable == null || !editable.mounted) {
      return;
    }
    final TextSelection selection = editable.textEditingValue.selection;
    final ScrollableState? scrollable = Scrollable.maybeOf(editable.context);
    if (!selection.isValid || scrollable == null) {
      return;
    }
    final RenderEditable render = editable.renderEditable;
    final RevealedOffset target = RenderAbstractViewport.of(render)
        .getOffsetToReveal(
          render,
          revealAlignment,
          rect: render.getLocalRectForCaret(
            TextPosition(offset: selection.start),
          ),
        );
    final ScrollPosition position = scrollable.position;
    position.jumpTo(
      target.offset.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  });
  WidgetsBinding.instance.ensureVisualUpdate();
}
