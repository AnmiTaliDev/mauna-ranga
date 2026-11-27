import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mauna/mauna.dart';

import '../bridge/generated/api/document.dart';
import '../focus/focus_mode_controller.dart';
import '../l10n/app_localizations.dart';
import '../widgets/app_dialog.dart';
import '../recovery/recovery_store.dart';
import '../settings/app_settings.dart';
import '../settings/settings_dialog.dart';
import '../window/title_bar.dart';
import '../window/window_controls.dart';
import 'caret.dart';
import 'command_palette_commands.dart';
import 'completion.dart';
import 'dialogs.dart';
import 'editor_controller.dart';
import 'find_bar.dart';
import 'notes_dialog.dart';
import 'outline_titles.dart';
import 'scene_order.dart';
import 'shortcuts.dart';
import 'smart_typing.dart';
import 'stats_dialog.dart';
import 'suggestion_controller.dart';
import 'suggestion_popup.dart';
import 'toolbar_menu.dart';

const Duration noticeDuration = Duration(seconds: 4);

const XTypeGroup fountainFiles = XTypeGroup(
  label: 'Fountain',
  extensions: <String>['fountain', 'spmd', 'txt'],
);
const XTypeGroup pdfFiles = XTypeGroup(
  label: 'PDF',
  extensions: <String>['pdf'],
);
const XTypeGroup fdxFiles = XTypeGroup(
  label: 'Final Draft',
  extensions: <String>['fdx'],
);
const XTypeGroup htmlFiles = XTypeGroup(
  label: 'HTML',
  extensions: <String>['html'],
);
const XTypeGroup textFiles = XTypeGroup(
  label: 'Text',
  extensions: <String>['txt'],
);

class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
    this.initialPath,
    this.recovery,
  });

  final AppSettings settings;

  final ValueChanged<AppSettings> onSettingsChanged;

  final String? initialPath;

  final RecoveryStore? recovery;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final EditorController _editor = EditorController(
    recovery: widget.recovery,
  );
  late final FocusModeController _focus = FocusModeController(
    sidebarOpen: widget.settings.sidebarOpen,
  );
  final FocusNode _documentFocus = FocusNode();
  String _lastText = '';
  TextSelection _lastSelection = const TextSelection.collapsed(offset: -1);
  final SuggestionController _suggestions = SuggestionController();
  String _lastTitle = '';
  bool _closing = false;
  late final AppLifecycleListener _lifecycle;
  final GlobalKey<FindBarState> _findBar = GlobalKey<FindBarState>();
  String? _findQuery;
  String? _notice;
  Timer? _noticeTimer;

  @override
  void initState() {
    super.initState();
    _editor.minutesPerPage = widget.settings.minutesPerPage;
    _editor.paper = widget.settings.paper;
    _editor.autosave = widget.settings.autosave;
    _editor.addListener(_onChanged);
    _editor.text.addListener(_onTextChanged);
    _focus.addListener(_onChanged);
    _documentFocus.addListener(_onChanged);
    _documentFocus.addListener(_onDocumentFocusChanged);
    _lifecycle = AppLifecycleListener(onExitRequested: _requestExit);
    unawaited(_start());
  }

  @override
  void didUpdateWidget(EditorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _editor.minutesPerPage = widget.settings.minutesPerPage;
    _editor.paper = widget.settings.paper;
    _editor.autosave = widget.settings.autosave;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _noticeTimer?.cancel();
    _editor.dispose();
    _suggestions.dispose();
    _focus.dispose();
    _documentFocus.dispose();
    super.dispose();
  }

  AppLocalizations get _l10n => AppLocalizations.of(context);

  Future<void> _start() async {
    final String? path = widget.initialPath;
    final RecoverySnapshot? snapshot = await widget.recovery?.read();
    if (snapshot != null && (path == null || snapshot.path == path)) {
      final String saved = await _savedText(snapshot.path);
      if (snapshot.text != saved && await _askRestore(snapshot)) {
        await _run(_l10n.errorRestore, () => _editor.restore(snapshot, saved));
        return;
      }
    }
    await widget.recovery?.clear();
    if (path == null) {
      await _editor.load('');
      return;
    }
    await _openPath(path);
  }

  Future<String> _savedText(String? path) async {
    if (path == null) {
      return '';
    }
    try {
      return await File(path).readAsString();
    } on FileSystemException {
      return '';
    }
  }

  Future<bool> _askRestore(RecoverySnapshot snapshot) async {
    if (!mounted) {
      return false;
    }
    final String? path = snapshot.path;
    final bool restore = await showConfirmDialog(
      context: context,
      title: _l10n.restoreTitle,
      message: path == null
          ? _l10n.restoreUntitled
          : _l10n.restoreFile(path.split(Platform.pathSeparator).last),
      confirmLabel: _l10n.restore,
      cancelLabel: _l10n.discard,
    );
    _documentFocus.requestFocus();
    return restore;
  }

  Future<AppExitResponse> _requestExit() async {
    if (_closing) {
      return AppExitResponse.cancel;
    }
    _closing = true;
    try {
      if (_editor.modified && _editor.autosaves) {
        await _save();
        if (_editor.modified) {
          return AppExitResponse.cancel;
        }
      }
      if (_editor.modified && mounted) {
        final UnsavedChoice choice = await showUnsavedDialog(
          context: context,
          name: _fileName(),
        );
        if (choice == UnsavedChoice.cancel) {
          return AppExitResponse.cancel;
        }
        if (choice == UnsavedChoice.save) {
          await _save();
          if (_editor.modified) {
            return AppExitResponse.cancel;
          }
        } else {
          await _editor.discardRecovery();
        }
      }
      return AppExitResponse.exit;
    } finally {
      _closing = false;
    }
  }

  void _onChanged() {
    setState(() {});
    if (WindowControls.available) {
      final String title = _windowTitle();
      if (title != _lastTitle) {
        _lastTitle = title;
        WindowControls.setTitle(title);
      }
    }
  }

  String _fileName() {
    final String? path = _editor.path;
    return path == null
        ? _l10n.untitledFileName
        : path.split(Platform.pathSeparator).last;
  }

  String _windowTitle() {
    final String name = _fileName();
    return _editor.modified ? '$name \u2022' : name;
  }

  void _onTextChanged() {
    final String text = _editor.text.text;
    final TextSelection selection = _editor.text.selection;
    if (text != _lastText) {
      _lastText = text;
      _focus.startWriting();
      _suggestions.show(_documentFocus.hasFocus ? _editor.suggestions() : null);
    } else {
      _focus.stopWriting();
      if (selection != _lastSelection) {
        _suggestions.hide();
      }
    }
    _lastSelection = selection;
  }

  void _onDocumentFocusChanged() {
    if (!_documentFocus.hasFocus) {
      _suggestions.hide();
    }
  }

  void _acceptSuggestion(int index) {
    final CompletionSession? session = _suggestions.sessionAt(index);
    if (session != null) {
      _editor.applyCompletion(session);
      _suggestions.hide();
      revealCaret(_documentFocus);
    }
  }

  bool _handleSuggestionKey(LogicalKeyboardKey key) {
    if (!_suggestions.visible) {
      return false;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _suggestions.move(1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _suggestions.move(-1);
    } else if (key == LogicalKeyboardKey.tab ||
        (key == LogicalKeyboardKey.enter && _suggestions.navigated)) {
      _acceptSuggestion(_suggestions.highlighted);
    } else {
      return false;
    }
    return true;
  }

  void _onPointerMoved(PointerHoverEvent event) {
    _focus.stopWriting();
  }

  Future<bool> _run(String failure, Future<void> Function() action) async {
    try {
      await action();
      return true;
    } on FileSystemException catch (error) {
      await _showError(failure, '${error.message}: ${error.path}.');
    } on String catch (error) {
      await _showError(failure, error);
    }
    return false;
  }

  Future<void> _export(
    String failure,
    String path,
    Future<void> Function() action,
  ) async {
    if (await _run(failure, action)) {
      _showNotice(_l10n.exportedFile(path.split(Platform.pathSeparator).last));
    }
  }

  void _showNotice(String message) {
    if (!mounted) {
      return;
    }
    _noticeTimer?.cancel();
    _noticeTimer = Timer(noticeDuration, () => setState(() => _notice = null));
    setState(() => _notice = message);
  }

  Future<void> _showError(String title, String message) async {
    if (!mounted) {
      return;
    }
    await showMessageDialog(context: context, title: title, message: message);
    _documentFocus.requestFocus();
  }

  String? _directory() {
    final String? path = _editor.path;
    return path == null ? null : File(path).parent.path;
  }

  String _suggestedName(String extension) {
    final String? path = _editor.path;
    final String name = path == null
        ? _l10n.untitledFileName
        : path.split(Platform.pathSeparator).last;
    final int dot = name.lastIndexOf('.');
    return '${dot > 0 ? name.substring(0, dot) : name}.$extension';
  }

  Future<String?> _saveLocation(XTypeGroup group, String extension) async {
    final FileSaveLocation? location = await getSaveLocation(
      acceptedTypeGroups: <XTypeGroup>[group],
      initialDirectory: _directory(),
      suggestedName: _suggestedName(extension),
    );
    _documentFocus.requestFocus();
    return location?.path;
  }

  Future<void> _newDocument() async {
    if (!await _confirmReplace()) {
      return;
    }
    await _editor.load('');
    await _editor.discardRecovery();
  }

  Future<void> _open() async {
    final XFile? file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[fountainFiles],
      initialDirectory: _directory(),
    );
    _documentFocus.requestFocus();
    if (file != null && await _confirmReplace()) {
      await _openPath(file.path);
    }
  }

  Future<void> _openRecent(String path) async {
    if (await _confirmReplace()) {
      await _openPath(path);
    }
  }

  Future<bool> _confirmReplace() async {
    if (!_editor.modified) {
      return true;
    }
    if (_editor.autosaves) {
      await _save();
      return !_editor.modified;
    }
    if (!mounted) {
      return false;
    }
    final UnsavedChoice choice = await showUnsavedDialog(
      context: context,
      name: _fileName(),
    );
    _documentFocus.requestFocus();
    if (choice == UnsavedChoice.save) {
      await _save();
      return !_editor.modified;
    }
    return choice == UnsavedChoice.discard;
  }

  Future<void> _importFdx() async {
    final XFile? file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[fdxFiles],
      initialDirectory: _directory(),
    );
    _documentFocus.requestFocus();
    if (file != null && await _confirmReplace()) {
      await _run(_l10n.errorImport, () => _editor.importFdx(file.path));
    }
  }

  Future<void> _openPath(String path) async {
    final bool opened = await _run(_l10n.errorOpen, () => _editor.open(path));
    widget.onSettingsChanged(
      opened
          ? widget.settings.withRecentFile(path)
          : widget.settings.withoutRecentFile(path),
    );
  }

  Future<void> _save() async {
    final String? path = _editor.path;
    if (path == null) {
      await _saveAs();
      return;
    }
    await _saveTo(path);
  }

  Future<void> _saveTo(String path) async {
    final bool saved = await _run(_l10n.errorSave, () => _editor.save(path));
    if (saved) {
      widget.onSettingsChanged(widget.settings.withRecentFile(path));
    }
  }

  Future<void> _saveAs() async {
    final String? path = await _saveLocation(fountainFiles, 'fountain');
    if (path != null) {
      await _saveTo(path);
    }
  }

  Future<void> _exportPdf() async {
    final String? path = await _saveLocation(pdfFiles, 'pdf');
    if (path != null) {
      await _export(
        _l10n.errorExportPdf,
        path,
        () => _editor.exportPdf(path, widget.settings, _l10n),
      );
    }
  }

  Future<void> _exportFdx() async {
    final String? path = await _saveLocation(fdxFiles, 'fdx');
    if (path != null) {
      await _export(_l10n.errorExportFdx, path, () => _editor.exportFdx(path));
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final bool plain =
        !HardwareKeyboard.instance.isControlPressed &&
        !HardwareKeyboard.instance.isAltPressed &&
        !HardwareKeyboard.instance.isMetaPressed &&
        !HardwareKeyboard.instance.isShiftPressed;
    if (event is KeyUpEvent || !plain || !_documentFocus.hasFocus) {
      return KeyEventResult.ignored;
    }
    if (_handleSuggestionKey(event.logicalKey)) {
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.tab &&
        _editor.complete()) {
      _suggestions.hide();
      return KeyEventResult.handled;
    }
    return _handleSmartKey(event.logicalKey)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  bool _handleSmartKey(LogicalKeyboardKey key) {
    final TextEditingValue value = _editor.text.value;
    if (!widget.settings.smartTyping ||
        (value.composing.isValid && !value.composing.isCollapsed)) {
      return false;
    }
    final TextEditingValue? next;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      next = smartEnter(value, _editor.text.elements);
    } else if (key == LogicalKeyboardKey.tab) {
      next = openParenthetical(value, _editor.text.elements);
    } else {
      return false;
    }
    if (next == null) {
      return false;
    }
    _editor.text.value = next;
    _suggestions.hide();
    keepCaretVisible(_documentFocus);
    return true;
  }

  Future<void> _exportHtml() async {
    final String? path = await _saveLocation(htmlFiles, 'html');
    if (path != null) {
      await _export(
        _l10n.errorExportHtml,
        path,
        () => _editor.exportHtml(path),
      );
    }
  }

  Future<void> _exportText() async {
    final String? path = await _saveLocation(textFiles, 'txt');
    if (path != null) {
      await _export(
        _l10n.errorExportText,
        path,
        () => _editor.exportText(path, widget.settings),
      );
    }
  }

  void _zoom(int steps) {
    widget.onSettingsChanged(widget.settings.zoomed(steps));
  }

  void _zoomIn() => _zoom(1);

  void _zoomOut() => _zoom(-1);

  void _zoomReset() {
    widget.onSettingsChanged(
      widget.settings.copyWith(textScale: const AppSettings().textScale),
    );
  }

  void _toggleSidebar() {
    _focus.toggleSidebar();
    widget.onSettingsChanged(
      widget.settings.copyWith(sidebarOpen: _focus.sidebarOpen),
    );
  }

  void _toggleFocusMode() {
    _focus.toggleFocusMode();
    _documentFocus.requestFocus();
  }

  void _goTo(int index) {
    _jumpTo(_editor.outline[index].offset);
    _documentFocus.requestFocus();
  }

  void _jumpTo(int offset) {
    _editor.text.selection = TextSelection.collapsed(offset: offset);
    revealCaret(_documentFocus);
  }

  void _moveSceneUp() => _moveScene(-1);

  void _moveSceneDown() => _moveScene(1);

  void _moveScene(int direction) {
    _editor.moveCurrentScene(direction);
    revealCaret(_documentFocus);
  }

  Future<void> _openNotes() async {
    final int? offset = await showAppDialog<int>(
      context: context,
      builder: (BuildContext context) => NotesDialog(notes: _editor.notes()),
    );
    if (offset != null) {
      _jumpTo(offset);
    }
    _documentFocus.requestFocus();
  }

  Future<void> _openStats() async {
    await showAppDialog<void>(
      context: context,
      builder: (BuildContext context) =>
          StatsDialog(stats: _editor.characterStats()),
    );
    _documentFocus.requestFocus();
  }

  void _reorderScene(int from, int to) {
    _editor.reorderScene(from, to);
    _documentFocus.requestFocus();
    revealCaret(_documentFocus);
  }

  void _openFind() {
    final TextSelection selection = _editor.text.selection;
    final String selected = selection.isValid && !selection.isCollapsed
        ? selection.textInside(_editor.text.text)
        : '';
    final String query = selected.contains('\n') ? '' : selected;
    final FindBarState? bar = _findBar.currentState;
    if (bar != null) {
      bar.focusQuery(query);
      return;
    }
    setState(() => _findQuery = query);
  }

  void _closeFind() {
    _editor.text.matches = <TextRange>[];
    setState(() => _findQuery = null);
    _documentFocus.requestFocus();
  }

  void _onEscape() {
    if (_suggestions.visible) {
      _suggestions.hide();
      return;
    }
    if (_findQuery != null) {
      _closeFind();
      return;
    }
    _focus.exitFocusMode();
  }

  Future<void> _openPalette() async {
    await showAppPopup<void>(
      context: context,
      builder: (BuildContext context) => MaunaCommandPalette(
        placeholder: _l10n.paletteHint,
        emptyLabel: _l10n.paletteEmpty,
        commands: editorCommands(
          l10n: _l10n,
          outline: _editor.outline,
          goTo: _goTo,
          find: _openFind,
          statistics: _openStats,
          notes: _openNotes,
          moveSceneUp: _moveSceneUp,
          moveSceneDown: _moveSceneDown,
          newDocument: _newDocument,
          open: _open,
          save: _save,
          saveAs: _saveAs,
          exportPdf: _exportPdf,
          importFdx: _importFdx,
          exportFdx: _exportFdx,
          exportHtml: _exportHtml,
          exportText: _exportText,
          focusMode: _focus.focusMode,
          toggleFocusMode: _toggleFocusMode,
          sidebarOpen: _focus.sidebarOpen,
          toggleSidebar: _toggleSidebar,
          settings: widget.settings,
          changeSettings: widget.onSettingsChanged,
          openSettings: _openSettings,
        ),
      ),
    );
    _documentFocus.requestFocus();
  }

  Future<void> _openSettings() async {
    await showAppDialog<void>(
      context: context,
      builder: (BuildContext context) => SettingsDialog(
        settings: widget.settings,
        onChanged: widget.onSettingsChanged,
      ),
    );
    _documentFocus.requestFocus();
  }

  List<String> _statusItems() {
    final int? pages = _editor.pages;
    final double? runtime = _editor.runtimeMinutes;
    return <String>[
      _l10n.statusWords(_editor.words),
      if (pages != null) _l10n.statusPages(pages),
      if (runtime != null) _l10n.statusRuntime(runtime.round()),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final MaunaThemeData theme = MaunaThemeData.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool dimmed =
        widget.settings.dimWhileTyping &&
        _focus.writing &&
        _documentFocus.hasFocus;
    final List<OutlineEntry> outline = _editor.outline;
    final int? current = _editor.currentOutlineIndex();
    final int? page = _editor.currentPage();
    final String? path = _editor.path;

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          commandShortcut(LogicalKeyboardKey.keyK): _openPalette,
          commandShortcut(LogicalKeyboardKey.keyB): _toggleSidebar,
          commandShortcut(LogicalKeyboardKey.comma): _openSettings,
          commandShortcut(LogicalKeyboardKey.keyF, shift: true):
              _toggleFocusMode,
          const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true):
              _moveSceneUp,
          const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true):
              _moveSceneDown,
          const SingleActivator(LogicalKeyboardKey.escape): _onEscape,
          commandShortcut(LogicalKeyboardKey.keyF): _openFind,
          commandShortcut(LogicalKeyboardKey.keyN): _newDocument,
          commandShortcut(LogicalKeyboardKey.keyO): _open,
          commandShortcut(LogicalKeyboardKey.keyS): _save,
          commandShortcut(LogicalKeyboardKey.equal): _zoomIn,
          commandShortcut(LogicalKeyboardKey.numpadAdd): _zoomIn,
          commandShortcut(LogicalKeyboardKey.minus): _zoomOut,
          commandShortcut(LogicalKeyboardKey.numpadSubtract): _zoomOut,
          commandShortcut(LogicalKeyboardKey.digit0): _zoomReset,
          commandShortcut(LogicalKeyboardKey.keyS, shift: true): _saveAs,
        },
        child: MouseRegion(
          onHover: _onPointerMoved,
          child: ColoredBox(
            color: theme.bgCanvas,
            child: Stack(
              children: <Widget>[
                Column(
                  children: <Widget>[
                    MaunaToolbar(
                      hidden: _focus.focusMode,
                      dimmed: dimmed,
                      center: WindowControls.available
                          ? WindowTitle(title: _windowTitle())
                          : null,
                      trailing: <Widget>[
                        if (WindowControls.available) ...windowButtons(l10n),
                      ],
                      leading: <Widget>[
                        ToolbarMenu(
                          label: l10n.menuFile,
                          entries: <MenuEntry>[
                            MenuEntry(
                              l10n.newDocument,
                              _newDocument,
                              shortcut: commandLabel('N'),
                            ),
                            MenuEntry(
                              l10n.open,
                              _open,
                              shortcut: commandLabel('O'),
                            ),
                            for (final String file
                                in widget.settings.recentFiles)
                              MenuEntry(
                                l10n.openRecent(
                                  file.split(Platform.pathSeparator).last,
                                ),
                                () => _openRecent(file),
                              ),
                            MenuEntry(
                              l10n.save,
                              _save,
                              shortcut: commandLabel('S'),
                            ),
                            MenuEntry(
                              l10n.saveAs,
                              _saveAs,
                              shortcut: commandLabel('Shift+S'),
                            ),
                            const MenuEntry.separator(),
                            MenuEntry(l10n.importFdx, _importFdx),
                            MenuEntry(l10n.exportPdf, _exportPdf),
                            MenuEntry(l10n.exportFdx, _exportFdx),
                            MenuEntry(l10n.exportHtml, _exportHtml),
                            MenuEntry(l10n.exportText, _exportText),
                            const MenuEntry.separator(),
                            MenuEntry(
                              l10n.settings,
                              _openSettings,
                              shortcut: commandLabel(','),
                            ),
                          ],
                        ),
                        ToolbarMenu(
                          label: l10n.menuView,
                          entries: <MenuEntry>[
                            MenuEntry(
                              l10n.menuCommands,
                              _openPalette,
                              shortcut: commandLabel('K'),
                            ),
                            MenuEntry(
                              _focus.sidebarOpen
                                  ? l10n.sidebarHide
                                  : l10n.sidebarShow,
                              _toggleSidebar,
                              shortcut: commandLabel('B'),
                            ),
                            MenuEntry(
                              l10n.findAndReplace,
                              _openFind,
                              shortcut: commandLabel('F'),
                            ),
                            MenuEntry(l10n.statistics, _openStats),
                            MenuEntry(l10n.notes, _openNotes),
                            MenuEntry(
                              l10n.moveSceneUp,
                              _moveSceneUp,
                              shortcut: 'Alt+Up',
                            ),
                            MenuEntry(
                              l10n.moveSceneDown,
                              _moveSceneDown,
                              shortcut: 'Alt+Down',
                            ),
                            MenuEntry(
                              l10n.zoomIn,
                              _zoomIn,
                              shortcut: commandLabel('='),
                            ),
                            MenuEntry(
                              l10n.zoomOut,
                              _zoomOut,
                              shortcut: commandLabel('-'),
                            ),
                            MenuEntry(
                              l10n.zoomReset,
                              _zoomReset,
                              shortcut: commandLabel('0'),
                            ),
                            MenuEntry(
                              l10n.focusModeEnter,
                              _toggleFocusMode,
                              shortcut: commandLabel('Shift+F'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          MaunaSidebar(
                            title: l10n.sidebarTitle,
                            items: sidebarTitles(outline),
                            selectedIndex: current,
                            onSelected: _goTo,
                            onReorder: _reorderScene,
                            canReorder: (int from, int to) =>
                                canMoveScene(outline, from, to),
                            collapsed: _focus.sidebarCollapsed,
                            dimmed: dimmed,
                          ),
                          Expanded(
                            child: Stack(
                              children: <Widget>[
                                Positioned.fill(
                                  child:
                                      NotificationListener<ScrollNotification>(
                                        onNotification:
                                            (ScrollNotification notification) {
                                              _suggestions.reposition();
                                              return false;
                                            },
                                        child: MaunaDocumentCanvas(
                                          key: ValueKey<int>(_editor.loadCount),
                                          controller: _editor.text,
                                          focusNode: _documentFocus,
                                          placeholder: l10n.documentPlaceholder,
                                          autofocus: true,
                                          contextMenuLabels:
                                              MaunaContextMenuLabels(
                                                cut: l10n.menuCut,
                                                copy: l10n.menuCopy,
                                                paste: l10n.menuPaste,
                                                selectAll: l10n.menuSelectAll,
                                              ),
                                        ),
                                      ),
                                ),
                                Positioned.fill(
                                  child: SuggestionLayer(
                                    suggestions: _suggestions,
                                    documentFocus: _documentFocus,
                                    onSelected: _acceptSuggestion,
                                  ),
                                ),
                                if (_findQuery case final String query)
                                  Positioned(
                                    top: theme.spacing.sm,
                                    right: theme.spacing.sm,
                                    child: FindBar(
                                      key: _findBar,
                                      text: _editor.text,
                                      initialQuery: query,
                                      onReveal: () =>
                                          revealCaret(_documentFocus),
                                      onClose: _closeFind,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    MaunaStatusBar(
                      dimmed: dimmed,
                      leading: _statusItems(),
                      trailing: <String>[
                        ?_notice,
                        if (_editor.autosaveError case final String reason)
                          l10n.autosaveFailed(reason),
                        if (page != null) l10n.statusCurrentPage(page),
                        if (current != null)
                          outline[current].title
                        else if (path != null)
                          path.split(Platform.pathSeparator).last,
                      ],
                    ),
                  ],
                ),
                if (WindowControls.available) const ResizeHandles(),
                if (_focus.focusMode)
                  Positioned(
                    top: theme.spacing.xs,
                    right: theme.spacing.xs,
                    child: MaunaToolbarRestoreButton(
                      onPressed: _focus.exitFocusMode,
                      label: l10n.showToolbar,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
