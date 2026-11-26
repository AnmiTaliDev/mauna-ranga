import 'package:flutter/widgets.dart';
import 'package:mauna/mauna.dart';

import '../l10n/app_localizations.dart';
import '../l10n/labels.dart';
import '../widgets/app_dialog.dart';
import 'app_settings.dart';

const double settingsBodyHeight = 440;
const double settingsNavWidth = 150;
const double previewHeight = 44;
const double accentSize = 20;
const List<double> minutesPerPageChoices = <double>[0.75, 1.0, 1.25, 1.5];
const String fontSample = 'INT. HOUSE - DAY';

enum _Section {
  appearance,
  document,
  editor,
  about;

  String label(AppLocalizations l10n) {
    return switch (this) {
      _Section.appearance => l10n.settingsAppearance,
      _Section.document => l10n.settingsDocument,
      _Section.editor => l10n.settingsEditor,
      _Section.about => l10n.settingsAbout,
    };
  }
}

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  final AppSettings settings;

  final ValueChanged<AppSettings> onChanged;

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late AppSettings _settings = widget.settings;
  _Section _section = _Section.appearance;

  void _update(AppSettings settings) {
    setState(() => _settings = settings);
    widget.onChanged(settings);
  }

  Widget _panel() {
    switch (_section) {
      case _Section.appearance:
        return _AppearancePanel(settings: _settings, onChanged: _update);
      case _Section.document:
        return _DocumentPanel(settings: _settings, onChanged: _update);
      case _Section.editor:
        return _EditorPanel(settings: _settings, onChanged: _update);
      case _Section.about:
        return const _AboutPanel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final MaunaThemeData theme = MaunaThemeData.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AppDialog(
      title: l10n.settings,
      child: SizedBox(
        height: settingsBodyHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            MaunaSidebar(
              width: settingsNavWidth,
              items: <String>[
                for (final _Section section in _Section.values)
                  section.label(l10n),
              ],
              selectedIndex: _section.index,
              onSelected: (int index) =>
                  setState(() => _section = _Section.values[index]),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: ValueKey<_Section>(_section),
                padding: EdgeInsets.all(theme.spacing.lg),
                child: _panel(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: MaunaThemeData.of(context).spacing.lg,
      children: children,
    );
  }
}

class _AppearancePanel extends StatelessWidget {
  const _AppearancePanel({required this.settings, required this.onChanged});

  final AppSettings settings;

  final ValueChanged<AppSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final MaunaThemeData theme = MaunaThemeData.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    return _Panel(
      children: <Widget>[
        MaunaFormSection(
          title: l10n.settingsTheme,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.all(theme.spacing.md),
              child: Row(
                spacing: theme.spacing.md,
                children: <Widget>[
                  for (final ThemePreset preset in ThemePreset.values)
                    Expanded(
                      child: _ThemeTile(
                        preview: settings.copyWith(preset: preset).theme(),
                        label: preset.label(l10n),
                        selected: settings.preset == preset,
                        onTap: () =>
                            onChanged(settings.copyWith(preset: preset)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        MaunaFormSection(
          children: <Widget>[
            MaunaFormRow(
              label: l10n.settingsAccent,
              description: settings.accent.label(l10n),
              control: Row(
                spacing: theme.spacing.sm,
                children: <Widget>[
                  for (final AccentChoice accent in AccentChoice.values)
                    _AccentDot(
                      color: accent.value.fill,
                      label: accent.label(l10n),
                      selected: settings.accent == accent,
                      onTap: () => onChanged(settings.copyWith(accent: accent)),
                    ),
                ],
              ),
            ),
            MaunaFormRow(
              label: l10n.settingsTextSize,
              description: l10n.settingsTextSizeDescription,
              below: MaunaSegmentedControl<double>(
                segments: <double, String>{
                  for (final double scale in textScales)
                    scale: l10n.percentValue((scale * 100).round()),
                },
                selected: settings.textScale,
                onChanged: (double scale) =>
                    onChanged(settings.copyWith(textScale: scale)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.preview,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final MaunaThemeData preview;

  final String label;

  final bool selected;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MaunaThemeData theme = MaunaThemeData.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: MaunaPressable(
        onPressed: onTap,
        builder: (BuildContext context, bool hovered, bool focused) {
          return Column(
            spacing: theme.spacing.xs,
            children: <Widget>[
              MaunaFocusRing(
                visible: selected || focused,
                radius: theme.radiusSm,
                child: Container(
                  height: previewHeight,
                  decoration: BoxDecoration(
                    color: preview.bgCanvas,
                    borderRadius: BorderRadius.circular(theme.radiusSm),
                    border: Border.all(
                      color: theme.line,
                      width: theme.metrics.borderWidth,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'Aa',
                    style: preview.uiStyle.copyWith(
                      fontSize: preview.typeScale.heading,
                    ),
                  ),
                ),
              ),
              Text(
                label,
                maxLines: 1,
                style: theme.uiStyle.copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AccentDot extends StatelessWidget {
  const _AccentDot({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Color color;

  final String label;

  final bool selected;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MaunaThemeData theme = MaunaThemeData.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: MaunaPressable(
        onPressed: onTap,
        builder: (BuildContext context, bool hovered, bool focused) {
          return MaunaFocusRing(
            visible: focused,
            radius: accentSize / 2,
            child: Container(
              width: accentSize,
              height: accentSize,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: selected
                  ? Center(
                      child: MaunaIcon(
                        MaunaGlyphs.check(),
                        color: theme.textOnAccent,
                        size: theme.metrics.smallIconSize,
                      ),
                    )
                  : null,
            ),
          );
        },
      ),
    );
  }
}

class _DocumentPanel extends StatelessWidget {
  const _DocumentPanel({required this.settings, required this.onChanged});

  final AppSettings settings;

  final ValueChanged<AppSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return _Panel(
      children: <Widget>[
        MaunaFormSection(
          title: l10n.settingsFont,
          footer: l10n.settingsFontDescription,
          children: <Widget>[
            for (final DocumentFont font in DocumentFont.values)
              _FontRow(
                font: font,
                selected: settings.font == font,
                onTap: () => onChanged(settings.copyWith(font: font)),
              ),
          ],
        ),
        MaunaFormSection(
          children: <Widget>[
            _SwitchRow(
              label: l10n.settingsPdfTitlePage,
              description: l10n.settingsPdfTitlePageDescription,
              value: settings.pdfTitlePage,
              onChanged: (bool value) =>
                  onChanged(settings.copyWith(pdfTitlePage: value)),
            ),
            _SwitchRow(
              label: l10n.settingsPdfPageNumbers,
              description: l10n.settingsPdfPageNumbersDescription,
              value: settings.pdfPageNumbers,
              onChanged: (bool value) =>
                  onChanged(settings.copyWith(pdfPageNumbers: value)),
            ),
            _SwitchRow(
              label: l10n.settingsPdfNotesPage,
              description: l10n.settingsPdfNotesPageDescription,
              value: settings.pdfNotesPage,
              onChanged: (bool value) =>
                  onChanged(settings.copyWith(pdfNotesPage: value)),
            ),
            MaunaFormRow(
              label: l10n.settingsPdfWatermark,
              description: l10n.settingsPdfWatermarkDescription,
              below: _WatermarkField(
                text: settings.pdfWatermark,
                onChanged: (String value) =>
                    onChanged(settings.copyWith(pdfWatermark: value)),
              ),
            ),
          ],
        ),
        MaunaFormSection(
          children: <Widget>[
            MaunaFormRow(
              label: l10n.paperSize,
              description: l10n.paperSizeDescription,
              below: MaunaSegmentedControl<PaperChoice>(
                segments: <PaperChoice, String>{
                  for (final PaperChoice paper in PaperChoice.values)
                    paper: paper.label(l10n),
                },
                selected: settings.paper,
                onChanged: (PaperChoice paper) =>
                    onChanged(settings.copyWith(paper: paper)),
              ),
            ),
            MaunaFormRow(
              label: l10n.settingsRuntime,
              description: l10n.settingsRuntimeDescription,
              below: MaunaSegmentedControl<double>(
                segments: <double, String>{
                  for (final double minutes in minutesPerPageChoices)
                    minutes: l10n.minutesValue(minutes),
                },
                selected: settings.minutesPerPage,
                onChanged: (double minutes) =>
                    onChanged(settings.copyWith(minutesPerPage: minutes)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _FontRow extends StatelessWidget {
  const _FontRow({
    required this.font,
    required this.selected,
    required this.onTap,
  });

  final DocumentFont font;

  final bool selected;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final MaunaThemeData theme = MaunaThemeData.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: MaunaPressable(
        onPressed: onTap,
        builder: (BuildContext context, bool hovered, bool focused) {
          return ColoredBox(
            color: hovered || focused
                ? theme.fill
                : theme.fill.withValues(alpha: 0),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: theme.spacing.md,
                vertical: theme.spacing.sm,
              ),
              child: Row(
                spacing: theme.spacing.lg,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          fontSample,
                          style: theme.docStyle.copyWith(
                            fontFamily: font.family,
                          ),
                        ),
                        Text(
                          '${font.family} · ${font.coverage(l10n)}',
                          style: theme.captionStyle,
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    MaunaIcon(MaunaGlyphs.check(), color: theme.accent),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String label;

  final String description;

  final bool value;

  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MaunaFormRow(
      label: label,
      description: description,
      control: MaunaSwitch(label: label, value: value, onChanged: onChanged),
    );
  }
}

class _WatermarkField extends StatefulWidget {
  const _WatermarkField({required this.text, required this.onChanged});

  final String text;

  final ValueChanged<String> onChanged;

  @override
  State<_WatermarkField> createState() => _WatermarkFieldState();
}

class _WatermarkFieldState extends State<_WatermarkField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.text,
  );
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaunaTextField(
      controller: _controller,
      focusNode: _focusNode,
      placeholder: AppLocalizations.of(context).watermarkPlaceholder,
      onChanged: widget.onChanged,
    );
  }
}

class _EditorPanel extends StatelessWidget {
  const _EditorPanel({required this.settings, required this.onChanged});

  final AppSettings settings;

  final ValueChanged<AppSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return _Panel(
      children: <Widget>[
        MaunaFormSection(
          children: <Widget>[
            MaunaFormRow(
              label: l10n.settingsLanguage,
              description: l10n.settingsLanguageDescription,
              below: MaunaSegmentedControl<AppLanguage>(
                segments: <AppLanguage, String>{
                  for (final AppLanguage language in AppLanguage.values)
                    language: language.label(l10n),
                },
                selected: settings.language,
                onChanged: (AppLanguage language) =>
                    onChanged(settings.copyWith(language: language)),
              ),
            ),
          ],
        ),
        MaunaFormSection(
          children: <Widget>[
            _SwitchRow(
              label: l10n.settingsSmartTyping,
              description: l10n.settingsSmartTypingDescription,
              value: settings.smartTyping,
              onChanged: (bool value) =>
                  onChanged(settings.copyWith(smartTyping: value)),
            ),
            _SwitchRow(
              label: l10n.settingsAutosave,
              description: l10n.settingsAutosaveDescription,
              value: settings.autosave,
              onChanged: (bool value) =>
                  onChanged(settings.copyWith(autosave: value)),
            ),
            _SwitchRow(
              label: l10n.settingsDim,
              description: l10n.settingsDimDescription,
              value: settings.dimWhileTyping,
              onChanged: (bool value) =>
                  onChanged(settings.copyWith(dimWhileTyping: value)),
            ),
          ],
        ),
      ],
    );
  }
}

class _AboutPanel extends StatelessWidget {
  const _AboutPanel();

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return _Panel(
      children: <Widget>[
        MaunaFormSection(
          children: <Widget>[
            MaunaFormRow(
              label: l10n.appTitle,
              description: l10n.aboutDescription,
            ),
            MaunaFormRow(
              label: l10n.aboutComponents,
              description: l10n.aboutComponentsText,
            ),
            MaunaFormRow(
              label: l10n.aboutLicense,
              description: l10n.aboutLicenseText,
            ),
          ],
        ),
      ],
    );
  }
}
