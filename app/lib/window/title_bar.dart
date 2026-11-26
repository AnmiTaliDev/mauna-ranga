import 'package:flutter/widgets.dart';
import 'package:mauna/mauna.dart';

import 'window_controls.dart';
import '../l10n/app_localizations.dart';

const double resizeBorder = 5;
const double resizeCorner = 12;

class WindowTitle extends StatelessWidget {
  const WindowTitle({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final MaunaThemeData theme = MaunaThemeData.of(context);
    return GestureDetector(
      key: const ValueKey<String>('title-drag-area'),
      behavior: HitTestBehavior.opaque,
      onPanStart: (DragStartDetails details) => WindowControls.startMove(),
      onDoubleTap: WindowControls.toggleMaximize,
      child: SizedBox.expand(
        child: Center(
          child: Text(
            title,
            style: theme.uiStyle.copyWith(fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

List<Widget> windowButtons(AppLocalizations l10n) {
  return <Widget>[
    MaunaToolbarButton(
      icon: _minimizeGlyph(),
      label: l10n.windowMinimize,
      onPressed: WindowControls.minimize,
    ),
    MaunaToolbarButton(
      icon: _maximizeGlyph(),
      label: l10n.windowMaximize,
      onPressed: WindowControls.toggleMaximize,
    ),
    MaunaToolbarButton(
      icon: MaunaGlyphs.close(),
      label: l10n.windowClose,
      onPressed: WindowControls.close,
    ),
  ];
}

class ResizeHandles extends StatelessWidget {
  const ResizeHandles({super.key});

  Widget _handle(
    ResizeEdge edge,
    MouseCursor cursor, {
    double? left,
    double? top,
    double? right,
    double? bottom,
    double? width,
    double? height,
  }) {
    return Positioned(
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      width: width,
      height: height,
      child: MouseRegion(
        cursor: cursor,
        child: GestureDetector(
          key: ValueKey<String>('resize-${edge.name}'),
          behavior: HitTestBehavior.opaque,
          onPanStart: (DragStartDetails details) =>
              WindowControls.startResize(edge),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        _handle(
          ResizeEdge.north,
          SystemMouseCursors.resizeUp,
          left: resizeCorner,
          right: resizeCorner,
          top: 0,
          height: resizeBorder,
        ),
        _handle(
          ResizeEdge.south,
          SystemMouseCursors.resizeDown,
          left: resizeCorner,
          right: resizeCorner,
          bottom: 0,
          height: resizeBorder,
        ),
        _handle(
          ResizeEdge.west,
          SystemMouseCursors.resizeLeft,
          left: 0,
          top: resizeCorner,
          bottom: resizeCorner,
          width: resizeBorder,
        ),
        _handle(
          ResizeEdge.east,
          SystemMouseCursors.resizeRight,
          right: 0,
          top: resizeCorner,
          bottom: resizeCorner,
          width: resizeBorder,
        ),
        _handle(
          ResizeEdge.northWest,
          SystemMouseCursors.resizeUpLeft,
          left: 0,
          top: 0,
          width: resizeCorner,
          height: resizeCorner,
        ),
        _handle(
          ResizeEdge.northEast,
          SystemMouseCursors.resizeUpRight,
          right: 0,
          top: 0,
          width: resizeCorner,
          height: resizeCorner,
        ),
        _handle(
          ResizeEdge.southWest,
          SystemMouseCursors.resizeDownLeft,
          left: 0,
          bottom: 0,
          width: resizeCorner,
          height: resizeCorner,
        ),
        _handle(
          ResizeEdge.southEast,
          SystemMouseCursors.resizeDownRight,
          right: 0,
          bottom: 0,
          width: resizeCorner,
          height: resizeCorner,
        ),
      ],
    );
  }
}

Path _minimizeGlyph() {
  return Path()
    ..moveTo(6, 12)
    ..lineTo(18, 12);
}

Path _maximizeGlyph() {
  return Path()..addRect(const Rect.fromLTWH(6, 6, 12, 12));
}
