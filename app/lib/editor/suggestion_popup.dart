import 'package:flutter/widgets.dart';
import 'package:mauna/mauna.dart';

import 'caret.dart';
import 'suggestion_controller.dart';

const double suggestionWidth = 280;

class SuggestionLayer extends StatefulWidget {
  const SuggestionLayer({
    super.key,
    required this.suggestions,
    required this.documentFocus,
    required this.onSelected,
  });

  final SuggestionController suggestions;

  final FocusNode documentFocus;

  final ValueChanged<int> onSelected;

  @override
  State<SuggestionLayer> createState() => _SuggestionLayerState();
}

class _SuggestionLayerState extends State<SuggestionLayer> {
  Rect? _caret;

  @override
  void initState() {
    super.initState();
    widget.suggestions.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.suggestions.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((Duration timeStamp) {
      if (mounted) {
        _locateCaret();
      }
    });
  }

  void _locateCaret() {
    final EditableTextState? editable = documentEditable(widget.documentFocus);
    final RenderObject? layer = context.findRenderObject();
    if (editable == null || layer is! RenderBox) {
      return;
    }
    final TextSelection selection = editable.textEditingValue.selection;
    if (!selection.isValid) {
      return;
    }
    final Rect local = editable.renderEditable.getLocalRectForCaret(
      selection.extent,
    );
    final Rect caret = Rect.fromPoints(
      layer.globalToLocal(editable.renderEditable.localToGlobal(local.topLeft)),
      layer.globalToLocal(
        editable.renderEditable.localToGlobal(local.bottomRight),
      ),
    );
    if (caret != _caret) {
      setState(() => _caret = caret);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Rect? caret = _caret;
    if (!widget.suggestions.visible || caret == null) {
      return const SizedBox.expand();
    }
    final MaunaThemeData theme = MaunaThemeData.of(context);
    final List<String> items = widget.suggestions.items;
    return CustomSingleChildLayout(
      delegate: _CaretLayout(caret, theme.spacing.xs),
      child: TextFieldTapRegion(
        child: SizedBox(
          width: suggestionWidth,
          child: MaunaMenu(
            children: <Widget>[
              for (int i = 0; i < items.length; i++)
                MaunaMenuItem(
                  label: items[i],
                  highlighted: i == widget.suggestions.highlighted,
                  onTap: () => widget.onSelected(i),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaretLayout extends SingleChildLayoutDelegate {
  const _CaretLayout(this.caret, this.gap);

  final Rect caret;

  final double gap;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return constraints.loosen();
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final bool fitsBelow = caret.bottom + gap + childSize.height <= size.height;
    final double top = fitsBelow
        ? caret.bottom + gap
        : caret.top - gap - childSize.height;
    final double right = size.width - childSize.width;
    return Offset(caret.left.clamp(0, right < 0 ? 0 : right), top);
  }

  @override
  bool shouldRelayout(_CaretLayout oldDelegate) {
    return oldDelegate.caret != caret || oldDelegate.gap != gap;
  }
}
