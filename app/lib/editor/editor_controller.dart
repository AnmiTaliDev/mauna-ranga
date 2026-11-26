import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../bridge/generated/api/document.dart';
import '../bridge/generated/api/export.dart' as bridge;
import '../bridge/generated/api/import.dart' as importer;
import '../bridge/generated/api/paper.dart';
import '../l10n/app_localizations.dart';
import '../l10n/app_localizations_en.dart';
import '../recovery/recovery_store.dart';
import '../settings/app_settings.dart';
import 'fountain_elements.dart';
import 'completion.dart';
import 'fountain_text_controller.dart';
import 'scene_order.dart';

PaperSize _bridgePaper(PaperChoice paper) {
  return switch (paper) {
    PaperChoice.usLetter => PaperSize.usLetter,
    PaperChoice.a4 => PaperSize.a4,
  };
}

AppLocalizations pdfLabels(AppSettings settings, AppLocalizations l10n) {
  return settings.font.hasCyrillic ? l10n : AppLocalizationsEn();
}

const Duration statsDelay = Duration(milliseconds: 300);

class EditorController extends ChangeNotifier {
  EditorController({
    this.recovery,
    this.recoveryDelay = const Duration(seconds: 2),
    this.autosaveDelay = const Duration(seconds: 2),
  }) {
    text.addListener(_onTextChanged);
  }

  final RecoveryStore? recovery;

  final Duration recoveryDelay;

  final Duration autosaveDelay;

  bool _autosave = false;
  Timer? _autosaveTimer;
  Future<void> _writes = Future<void>.value();
  String? autosaveError;

  set autosave(bool value) {
    if (value == _autosave) {
      return;
    }
    _autosave = value;
    _scheduleAutosave();
  }

  bool get autosaves => _autosave && path != null;

  final FountainTextController text = FountainTextController();

  DocumentHandle? _handle;
  String _lastText = '';
  int _generation = 0;
  Timer? _statsTimer;
  Timer? _recoveryTimer;
  String _savedText = '';
  CompletionSession? _completion;

  String? path;
  int loadCount = 0;
  List<OutlineEntry> outline = <OutlineEntry>[];
  int words = 0;
  int? pages;
  double? runtimeMinutes;
  List<PageSnapshot> _pageRanges = <PageSnapshot>[];
  double _minutesPerPage = const AppSettings().minutesPerPage;

  PaperChoice _paper = const AppSettings().paper;

  set paper(PaperChoice value) {
    if (value == _paper) {
      return;
    }
    _paper = value;
    _scheduleStats();
  }

  set minutesPerPage(double value) {
    if (value == _minutesPerPage) {
      return;
    }
    _minutesPerPage = value;
    _scheduleStats();
  }

  @override
  void dispose() {
    _statsTimer?.cancel();
    _recoveryTimer?.cancel();
    _autosaveTimer?.cancel();
    text.dispose();
    _handle?.dispose();
    super.dispose();
  }

  Future<void> load(String source, {String? path}) async {
    _autosaveTimer?.cancel();
    autosaveError = null;
    await _replaceHandle(source);
    this.path = path;
    _savedText = source;
    loadCount++;
    text.value = TextEditingValue(
      text: source,
      selection: const TextSelection.collapsed(offset: 0),
    );
  }

  Future<void> open(String path) async {
    final String source = await File(path).readAsString();
    await load(source, path: path);
    await recovery?.clear();
  }

  Future<void> restore(RecoverySnapshot snapshot, String saved) async {
    await load(snapshot.text, path: snapshot.path);
    _savedText = saved;
    await _syncRecovery();
  }

  Future<void> save(String path) {
    final String current = text.text;
    final int generation = _generation;
    final Future<void> write = _writes.then(
      (_) => _write(path, current, generation),
    );
    _writes = write.then((_) {}, onError: (Object _) {});
    return write;
  }

  Future<void> _write(String path, String current, int generation) async {
    await File(path).writeAsString(current);
    if (generation != _generation) {
      return;
    }
    this.path = path;
    _savedText = current;
    autosaveError = null;
    await recovery?.clear();
    notifyListeners();
  }

  void _scheduleAutosave() {
    _autosaveTimer?.cancel();
    if (autosaves && modified) {
      _autosaveTimer = Timer(autosaveDelay, () => unawaited(_saveNow()));
    }
  }

  Future<void> _saveNow() async {
    try {
      await save(path!);
    } on FileSystemException catch (error) {
      autosaveError = error.message;
      notifyListeners();
    }
  }

  bool get modified => text.text != _savedText;

  Future<void> discardRecovery() async {
    _recoveryTimer?.cancel();
    await recovery?.clear();
  }

  Future<void> exportPdf(
    String path,
    AppSettings settings,
    AppLocalizations l10n,
  ) async {
    final String prefix = settings.font.filePrefix;
    final AppLocalizations labels = pdfLabels(settings, l10n);
    final Uint8List bytes = await bridge.exportPdf(
      handle: _handle!,
      fonts: bridge.FontFiles(
        regular: await _font('$prefix-Regular.ttf'),
        bold: await _font('$prefix-Bold.ttf'),
        italic: await _font('$prefix-Italic.ttf'),
        boldItalic: await _font('$prefix-BoldItalic.ttf'),
      ),
      settings: bridge.PdfSettings(
        titlePage: settings.pdfTitlePage,
        pageNumbers: settings.pdfPageNumbers,
        notesPage: settings.pdfNotesPage,
        paper: _bridgePaper(settings.paper),
        notesTitle: labels.notesPageTitle,
        notesBeforeFirstScene: labels.notesBeforeFirstScene,
        watermark: settings.pdfWatermark,
      ),
    );
    await File(path).writeAsBytes(bytes);
  }

  Future<void> exportFdx(String path) async {
    await File(path).writeAsString(await bridge.exportFdx(handle: _handle!));
  }

  int? currentOutlineIndex() {
    final int caret = text.selection.baseOffset;
    int? current;
    for (int i = 0; i < outline.length; i++) {
      if (outline[i].offset <= caret) {
        current = i;
      }
    }
    return current;
  }

  int? currentPage() {
    final TextSelection selection = text.selection;
    if (!selection.isValid || text.elements.isEmpty) {
      return null;
    }
    int element = 0;
    while (element + 1 < text.elements.length &&
        text.elements[element + 1].start <= selection.extentOffset) {
      element++;
    }
    for (final PageSnapshot page in _pageRanges) {
      if (page.firstElement <= element && element < page.endElement) {
        return page.number;
      }
    }
    return null;
  }

  Future<void> importFdx(String path) async {
    final String fountain = await importer.importFdx(
      xml: await File(path).readAsString(),
    );
    await load(fountain);
    _savedText = '';
    await _syncRecovery();
  }

  Future<void> exportHtml(String path) async {
    await File(path).writeAsString(await bridge.exportHtml(handle: _handle!));
  }

  Future<void> exportText(String path, AppSettings settings) async {
    await File(path).writeAsString(
      await bridge.exportText(
        handle: _handle!,
        paper: _bridgePaper(settings.paper),
      ),
    );
  }

  List<NoteItem> notes() {
    return documentNotes(handle: _handle!);
  }

  List<CharacterStat> characterStats() {
    return documentCharacterStats(handle: _handle!);
  }

  CompletionSession? suggestions() {
    final TextSelection selection = text.selection;
    final String source = text.text;
    if (!selection.isValid || !selection.isCollapsed) {
      return null;
    }
    final int caret = selection.baseOffset;
    if (caret == 0 || (caret < source.length && source[caret] != '\n')) {
      return null;
    }
    final int lineStart = source.lastIndexOf('\n', caret - 1) + 1;
    if (lineStart > 1 && source[lineStart - 2] != '\n') {
      return null;
    }
    final List<String> matches = lineSuggestions(
      source.substring(lineStart, caret),
      source,
      text.elements,
      lineStart,
    );
    return matches.isEmpty ? null : CompletionSession(lineStart, matches, 0);
  }

  bool complete() {
    final CompletionSession? session = _nextCycle() ?? suggestions();
    if (session == null) {
      return false;
    }
    applyCompletion(session);
    return true;
  }

  CompletionSession? _nextCycle() {
    final CompletionSession? previous = _completion;
    final TextSelection selection = text.selection;
    if (previous == null || !selection.isValid || !selection.isCollapsed) {
      return null;
    }
    final String applied = previous.matches[previous.index];
    final int end = previous.lineStart + applied.length;
    if (selection.baseOffset != end ||
        end > text.text.length ||
        text.text.substring(previous.lineStart, end) != applied) {
      return null;
    }
    return CompletionSession(
      previous.lineStart,
      previous.matches,
      (previous.index + 1) % previous.matches.length,
    );
  }

  void applyCompletion(CompletionSession session) {
    final String match = session.matches[session.index];
    _completion = session;
    text.value = TextEditingValue(
      text: text.text.replaceRange(
        session.lineStart,
        text.selection.baseOffset,
        match,
      ),
      selection: TextSelection.collapsed(
        offset: session.lineStart + match.length,
      ),
    );
  }

  void moveCurrentScene(int direction) {
    final int? index = currentOutlineIndex();
    if (index == null) {
      return;
    }
    _applyMove(moveScene(text.text, outline, index, direction));
  }

  void reorderScene(int from, int to) {
    _applyMove(moveSceneTo(text.text, outline, from, to));
  }

  void _applyMove(SceneMove? move) {
    if (move == null) {
      return;
    }
    text.value = TextEditingValue(
      text: move.text,
      selection: TextSelection.collapsed(offset: move.caret),
    );
  }

  Future<Uint8List> _font(String file) async {
    final ByteData data = await rootBundle.load('fonts/$file');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<void> _replaceHandle(String source) async {
    final DocumentHandle handle = await createDocument(source: source);
    _handle?.dispose();
    _handle = handle;
    _generation++;
    _lastText = source;
    text.elements = <FountainElement>[];
    final DocumentSnapshot snapshot = documentSnapshot(handle: handle);
    applySnapshot(text.elements, snapshot);
    _refresh(handle, snapshot);
  }

  void _onTextChanged() {
    final DocumentHandle? handle = _handle;
    final String current = text.text;
    if (handle == null || current == _lastText) {
      notifyListeners();
      return;
    }
    final TextEdit edit = _diff(_lastText, current);
    _lastText = current;
    _scheduleRecovery();
    _scheduleAutosave();
    try {
      final DocumentSnapshot snapshot = applyEdit(handle: handle, edit: edit);
      applySnapshot(text.elements, snapshot);
      _refresh(handle, snapshot);
    } catch (error) {
      unawaited(_replaceHandle(current));
    }
  }

  void _refresh(DocumentHandle handle, DocumentSnapshot snapshot) {
    words = snapshot.wordCount;
    outline = documentOutline(handle: handle);
    _scheduleStats();
    notifyListeners();
  }

  void _scheduleRecovery() {
    if (recovery == null) {
      return;
    }
    _recoveryTimer?.cancel();
    _recoveryTimer = Timer(recoveryDelay, () => unawaited(_syncRecovery()));
  }

  Future<void> _syncRecovery() async {
    final RecoveryStore? store = recovery;
    if (store == null) {
      return;
    }
    final String current = text.text;
    try {
      if (current == _savedText) {
        await store.clear();
      } else {
        await store.write(path, current);
      }
    } on FileSystemException {
      return;
    }
  }

  void _scheduleStats() {
    _statsTimer?.cancel();
    _statsTimer = Timer(statsDelay, _updateStats);
  }

  Future<void> _updateStats() async {
    final int generation = _generation;
    final (DocumentStats stats, List<PageSnapshot> ranges) = await (
      documentStats(
        handle: _handle!,
        settings: PageSettings(
          minutesPerPage: _minutesPerPage,
          paper: _bridgePaper(_paper),
        ),
      ),
      paginate(handle: _handle!, paper: _bridgePaper(_paper)),
    ).wait;
    if (generation != _generation) {
      return;
    }
    _pageRanges = ranges;
    pages = stats.pages;
    runtimeMinutes = stats.runtimeMinutes;
    notifyListeners();
  }
}

TextEdit _diff(String before, String after) {
  final int limit = before.length < after.length ? before.length : after.length;
  int start = 0;
  while (start < limit && before.codeUnitAt(start) == after.codeUnitAt(start)) {
    start++;
  }
  int oldEnd = before.length;
  int newEnd = after.length;
  while (oldEnd > start &&
      newEnd > start &&
      before.codeUnitAt(oldEnd - 1) == after.codeUnitAt(newEnd - 1)) {
    oldEnd--;
    newEnd--;
  }
  if (start > 0 && _isHighSurrogate(before.codeUnitAt(start - 1))) {
    start--;
  }
  if (oldEnd < before.length && _isLowSurrogate(before.codeUnitAt(oldEnd))) {
    oldEnd++;
    newEnd++;
  }
  return TextEdit(
    start: start,
    end: oldEnd,
    replacement: after.substring(start, newEnd),
  );
}

bool _isHighSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;
