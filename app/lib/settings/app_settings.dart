import 'package:flutter/widgets.dart';
import 'package:mauna/mauna.dart';

enum ThemePreset {
  paper,
  sepia,
  ink,
  midnight;

  bool get isLight => this == ThemePreset.paper || this == ThemePreset.sepia;
}

enum AccentChoice {
  steelBlue(MaunaAccents.steelBlue),
  graphite(MaunaAccents.graphite),
  coolTeal(MaunaAccents.coolTeal),
  indigo(MaunaAccents.indigo);

  const AccentChoice(this.value);

  final MaunaAccent value;
}

enum DocumentFont {
  courierPrime('Courier Prime', 'CourierPrime', false),
  jetBrainsMono('JetBrains Mono', 'JetBrainsMono', true);

  const DocumentFont(this.family, this.filePrefix, this.hasCyrillic);

  final String family;

  final String filePrefix;

  final bool hasCyrillic;
}

enum PaperChoice { usLetter, a4 }

enum AppLanguage {
  system(null),
  english(Locale('en')),
  russian(Locale('ru'));

  const AppLanguage(this.locale);

  final Locale? locale;
}

const int recentFilesLimit = 10;

const List<double> textScales = <double>[
  0.75,
  0.875,
  1.0,
  1.125,
  1.25,
  1.5,
  1.75,
  2.0,
];

class AppSettings {
  const AppSettings({
    this.preset = ThemePreset.paper,
    this.accent = AccentChoice.steelBlue,
    this.font = DocumentFont.courierPrime,
    this.dimWhileTyping = true,
    this.smartTyping = true,
    this.autosave = false,
    this.sidebarOpen = true,
    this.textScale = 1.0,
    this.minutesPerPage = 1.0,
    this.recentFiles = const <String>[],
    this.pdfTitlePage = true,
    this.pdfPageNumbers = true,
    this.pdfNotesPage = false,
    this.language = AppLanguage.system,
    this.paper = PaperChoice.usLetter,
    this.pdfWatermark = '',
  });

  factory AppSettings.fromJson(Map<String, Object?> json) {
    const AppSettings defaults = AppSettings();
    final Object? dim = json['dimWhileTyping'];
    final Object? smart = json['smartTyping'];
    final Object? minutes = json['minutesPerPage'];
    final Object? recent = json['recentFiles'];
    final Object? titlePage = json['pdfTitlePage'];
    final Object? pageNumbers = json['pdfPageNumbers'];
    final Object? watermark = json['pdfWatermark'];
    final Object? notesPage = json['pdfNotesPage'];
    final Object? textScale = json['textScale'];
    final Object? sidebarOpen = json['sidebarOpen'];
    final Object? autosave = json['autosave'];
    return AppSettings(
      preset: _byName(ThemePreset.values, json['theme'], defaults.preset),
      accent: _byName(AccentChoice.values, json['accent'], defaults.accent),
      font: _byName(DocumentFont.values, json['font'], defaults.font),
      language: _byName(
        AppLanguage.values,
        json['language'],
        defaults.language,
      ),
      paper: _byName(PaperChoice.values, json['paper'], defaults.paper),
      dimWhileTyping: dim is bool ? dim : defaults.dimWhileTyping,
      autosave: autosave is bool ? autosave : defaults.autosave,
      sidebarOpen: sidebarOpen is bool ? sidebarOpen : defaults.sidebarOpen,
      textScale: textScale is num && textScales.contains(textScale.toDouble())
          ? textScale.toDouble()
          : defaults.textScale,
      smartTyping: smart is bool ? smart : defaults.smartTyping,
      minutesPerPage: minutes is num && minutes > 0
          ? minutes.toDouble()
          : defaults.minutesPerPage,
      recentFiles: recent is List<Object?>
          ? recent.whereType<String>().take(recentFilesLimit).toList()
          : defaults.recentFiles,
      pdfTitlePage: titlePage is bool ? titlePage : defaults.pdfTitlePage,
      pdfPageNumbers: pageNumbers is bool
          ? pageNumbers
          : defaults.pdfPageNumbers,
      pdfNotesPage: notesPage is bool ? notesPage : defaults.pdfNotesPage,
      pdfWatermark: watermark is String ? watermark : defaults.pdfWatermark,
    );
  }

  final ThemePreset preset;

  final AccentChoice accent;

  final DocumentFont font;

  final bool dimWhileTyping;

  final bool smartTyping;

  final bool autosave;

  final bool sidebarOpen;

  final double textScale;

  final double minutesPerPage;

  final List<String> recentFiles;

  final bool pdfTitlePage;

  final bool pdfPageNumbers;

  final bool pdfNotesPage;

  final AppLanguage language;

  final PaperChoice paper;

  final String pdfWatermark;

  AppSettings copyWith({
    ThemePreset? preset,
    AccentChoice? accent,
    DocumentFont? font,
    bool? dimWhileTyping,
    bool? smartTyping,
    bool? autosave,
    bool? sidebarOpen,
    double? textScale,
    double? minutesPerPage,
    List<String>? recentFiles,
    bool? pdfTitlePage,
    bool? pdfPageNumbers,
    bool? pdfNotesPage,
    AppLanguage? language,
    PaperChoice? paper,
    String? pdfWatermark,
  }) {
    return AppSettings(
      preset: preset ?? this.preset,
      accent: accent ?? this.accent,
      font: font ?? this.font,
      dimWhileTyping: dimWhileTyping ?? this.dimWhileTyping,
      smartTyping: smartTyping ?? this.smartTyping,
      autosave: autosave ?? this.autosave,
      sidebarOpen: sidebarOpen ?? this.sidebarOpen,
      textScale: textScale ?? this.textScale,
      minutesPerPage: minutesPerPage ?? this.minutesPerPage,
      recentFiles: recentFiles ?? this.recentFiles,
      pdfTitlePage: pdfTitlePage ?? this.pdfTitlePage,
      pdfPageNumbers: pdfPageNumbers ?? this.pdfPageNumbers,
      pdfNotesPage: pdfNotesPage ?? this.pdfNotesPage,
      language: language ?? this.language,
      paper: paper ?? this.paper,
      pdfWatermark: pdfWatermark ?? this.pdfWatermark,
    );
  }

  AppSettings zoomed(int steps) {
    final int index = textScales.indexOf(textScale) + steps;
    return copyWith(
      textScale: textScales[index.clamp(0, textScales.length - 1)],
    );
  }

  AppSettings withRecentFile(String path) {
    return copyWith(
      recentFiles: <String>[
        path,
        ...recentFiles.where((String file) => file != path),
      ].take(recentFilesLimit).toList(),
    );
  }

  AppSettings withoutRecentFile(String path) {
    return copyWith(
      recentFiles: recentFiles.where((String file) => file != path).toList(),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'theme': preset.name,
      'accent': accent.name,
      'font': font.name,
      'dimWhileTyping': dimWhileTyping,
      'smartTyping': smartTyping,
      'autosave': autosave,
      'sidebarOpen': sidebarOpen,
      'textScale': textScale,
      'minutesPerPage': minutesPerPage,
      'recentFiles': recentFiles,
      'pdfTitlePage': pdfTitlePage,
      'pdfPageNumbers': pdfPageNumbers,
      'pdfNotesPage': pdfNotesPage,
      'language': language.name,
      'paper': paper.name,
      'pdfWatermark': pdfWatermark,
    };
  }

  MaunaThemeData theme() {
    final Color accentColor = preset.isLight
        ? accent.value.light
        : accent.value.dark;
    final MaunaThemeData base = switch (preset) {
      ThemePreset.paper => MaunaThemeData.light(accent: accentColor),
      ThemePreset.sepia => MaunaThemeData.sepia(accent: accentColor),
      ThemePreset.ink => MaunaThemeData.dark(accent: accentColor),
      ThemePreset.midnight => MaunaThemeData.midnight(accent: accentColor),
    };
    return base.copyWith(
      fontDoc: font.family,
      typeScale: _typeScale(base.typeScale, textScale),
      metrics: _metrics(base.metrics, textScale),
    );
  }
}

MaunaTypeScale _typeScale(MaunaTypeScale base, double scale) {
  return MaunaTypeScale(
    caption: base.caption,
    ui: base.ui,
    doc: base.doc * scale,
    heading: base.heading,
    title: base.title,
    lineHeightTitle: base.lineHeightTitle,
    labelLetterSpacing: base.labelLetterSpacing,
    inlineCodeScale: base.inlineCodeScale,
  );
}

MaunaMetrics _metrics(MaunaMetrics base, double scale) {
  return MaunaMetrics(
    toolbarHeight: base.toolbarHeight,
    toolbarButtonSize: base.toolbarButtonSize,
    restoreButtonSize: base.restoreButtonSize,
    statusBarHeight: base.statusBarHeight,
    sidebarWidth: base.sidebarWidth,
    listItemPaddingY: base.listItemPaddingY,
    listItemGap: base.listItemGap,
    documentColumnWidth: base.documentColumnWidth * scale,
    borderWidth: base.borderWidth,
    cursorWidth: base.cursorWidth,
    iconSize: base.iconSize,
    smallIconSize: base.smallIconSize,
    chipIconSize: base.chipIconSize,
    iconStrokeWidth: base.iconStrokeWidth,
    focusRingWidth: base.focusRingWidth,
    popupShadowBlur: base.popupShadowBlur,
    popupShadowOffsetY: base.popupShadowOffsetY,
    modalBarrierOpacity: base.modalBarrierOpacity,
    dimmedChromeOpacity: base.dimmedChromeOpacity,
    separatorOpacity: base.separatorOpacity,
    paletteWidth: base.paletteWidth,
    paletteMaxHeight: base.paletteMaxHeight,
    dialogWidth: base.dialogWidth,
    dialogEnterScale: base.dialogEnterScale,
  );
}

T _byName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final T value in values) {
    if (value.name == name) {
      return value;
    }
  }
  return fallback;
}
