import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mauna/mauna.dart';

import '../l10n/app_localizations.dart';
import '../widgets/dialog_text_field.dart';
import 'fountain_text_controller.dart';
import 'search.dart';

const double findBarWidth = 360;

class FindBar extends StatefulWidget {
  const FindBar({
    super.key,
    required this.text,
    required this.initialQuery,
    required this.onReveal,
    required this.onClose,
  });

  final FountainTextController text;

  final String initialQuery;

  final VoidCallback onReveal;

  final VoidCallback onClose;

  @override
  State<FindBar> createState() => FindBarState();
}

class FindBarState extends State<FindBar> {
  late final TextEditingController _find = TextEditingController(
    text: widget.initialQuery,
  );
  final TextEditingController _replace = TextEditingController();
  final FocusNode _findFocus = FocusNode();
  final FocusNode _replaceFocus = FocusNode();
  bool _wholeWord = false;
  int? _replaced;
  String _lastQuery = '';
  String _lastText = '';
  List<TextRange> _matches = <TextRange>[];

  @override
  void initState() {
    super.initState();
    _lastQuery = widget.initialQuery;
    widget.text.addListener(_onDocumentChanged);
    _find.addListener(_onQueryChanged);
    WidgetsBinding.instance.addPostFrameCallback((Duration timeStamp) {
      if (mounted) {
        focusQuery('');
        _updateMatches();
      }
    });
  }

  @override
  void dispose() {
    widget.text.removeListener(_onDocumentChanged);
    _find.dispose();
    _replace.dispose();
    _findFocus.dispose();
    _replaceFocus.dispose();
    super.dispose();
  }

  void focusQuery(String query) {
    if (query.isNotEmpty) {
      _find.text = query;
    }
    _find.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _find.text.length,
    );
    _findFocus.requestFocus();
  }

  void _onDocumentChanged() {
    if (widget.text.text != _lastText) {
      _updateMatches();
    } else {
      setState(() {});
    }
  }

  void _onQueryChanged() {
    if (_find.text == _lastQuery) {
      return;
    }
    _lastQuery = _find.text;
    _replaced = null;
    _updateMatches();
    _selectFrom(widget.text.selection.start);
  }

  void _updateMatches() {
    _lastText = widget.text.text;
    setState(() {
      _matches = findMatches(_lastText, _find.text, wholeWord: _wholeWord);
    });
    widget.text.matches = _matches;
  }

  void _selectFrom(int offset) {
    if (_matches.isEmpty) {
      return;
    }
    final TextRange match = _matches.firstWhere(
      (TextRange range) => range.start >= offset,
      orElse: () => _matches.first,
    );
    widget.text.selection = TextSelection(
      baseOffset: match.start,
      extentOffset: match.end,
    );
    widget.onReveal();
  }

  void _next() {
    if (findNext(widget.text, _find.text, wholeWord: _wholeWord)) {
      widget.onReveal();
    }
  }

  void _previous() {
    if (findPrevious(widget.text, _find.text, wholeWord: _wholeWord)) {
      widget.onReveal();
    }
  }

  void _replaceOne() {
    _replaced = null;
    if (replaceCurrent(
      widget.text,
      _find.text,
      _replace.text,
      wholeWord: _wholeWord,
    )) {
      widget.onReveal();
    }
  }

  void _replaceEvery() {
    final int count = replaceAll(
      widget.text,
      _find.text,
      _replace.text,
      wholeWord: _wholeWord,
    );
    setState(() => _replaced = count);
  }

  void _toggleWholeWord() {
    _wholeWord = !_wholeWord;
    _replaced = null;
    _updateMatches();
  }

  String _status(AppLocalizations l10n) {
    final int? replaced = _replaced;
    if (replaced != null && replaced > 0) {
      return l10n.replacedCount(replaced);
    }
    if (_find.text.isEmpty) {
      return '';
    }
    if (_matches.isEmpty) {
      return l10n.noMatches;
    }
    final TextSelection selection = widget.text.selection;
    final int current = _matches.indexWhere(
      (TextRange range) =>
          range.start == selection.start && range.end == selection.end,
    );
    return current < 0
        ? l10n.matchTotal(_matches.length)
        : l10n.matchPosition(current + 1, _matches.length);
  }

  @override
  Widget build(BuildContext context) {
    final MaunaThemeData theme = MaunaThemeData.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: SizedBox(
        width: findBarWidth,
        child: MaunaPopup(
          child: Padding(
            padding: EdgeInsets.all(theme.spacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: theme.spacing.xs,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(l10n.findAndReplace, style: theme.labelStyle),
                    ),
                    MaunaToolbarButton(
                      icon: MaunaGlyphs.close(),
                      label: l10n.close,
                      onPressed: widget.onClose,
                    ),
                  ],
                ),
                CallbackShortcuts(
                  bindings: <ShortcutActivator, VoidCallback>{
                    const SingleActivator(LogicalKeyboardKey.enter): _next,
                    const SingleActivator(
                      LogicalKeyboardKey.enter,
                      shift: true,
                    ): _previous,
                  },
                  child: DialogTextField(
                    controller: _find,
                    focusNode: _findFocus,
                    placeholder: l10n.findPlaceholder,
                  ),
                ),
                CallbackShortcuts(
                  bindings: <ShortcutActivator, VoidCallback>{
                    const SingleActivator(LogicalKeyboardKey.enter):
                        _replaceOne,
                  },
                  child: DialogTextField(
                    controller: _replace,
                    focusNode: _replaceFocus,
                    placeholder: l10n.replacePlaceholder,
                  ),
                ),
                Wrap(
                  spacing: theme.spacing.xs,
                  runSpacing: theme.spacing.xs,
                  children: <Widget>[
                    MaunaToolbarChip(
                      label: l10n.findPrevious,
                      onPressed: _previous,
                    ),
                    MaunaToolbarChip(label: l10n.findNext, onPressed: _next),
                    MaunaToolbarChip(
                      label: l10n.replace,
                      onPressed: _replaceOne,
                    ),
                    MaunaToolbarChip(
                      label: l10n.replaceAll,
                      onPressed: _replaceEvery,
                    ),
                    MaunaToolbarChip(
                      label: _wholeWord ? l10n.wholeWordOn : l10n.wholeWordOff,
                      onPressed: _toggleWholeWord,
                    ),
                  ],
                ),
                Text(
                  _status(l10n),
                  style: theme.uiStyle.copyWith(color: theme.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
