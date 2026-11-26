import 'package:flutter_test/flutter_test.dart';
import 'package:mauna/mauna.dart';
import 'package:mauna_ranga/settings/app_settings.dart';

void main() {
  test('zoom steps stay inside the allowed sizes', () {
    const AppSettings settings = AppSettings();
    expect(settings.zoomed(1).textScale, 1.125);
    expect(settings.zoomed(-9).textScale, textScales.first);
    expect(settings.zoomed(9).textScale, textScales.last);
  });

  test('the text size scales the document font and column only', () {
    final MaunaThemeData theme = const AppSettings(textScale: 1.5).theme();
    expect(theme.typeScale.doc, MaunaTypeScale.standard.doc * 1.5);
    expect(theme.typeScale.ui, MaunaTypeScale.standard.ui);
    expect(
      theme.metrics.documentColumnWidth,
      MaunaMetrics.standard.documentColumnWidth * 1.5,
    );
  });

  test('the text size is stored and unknown values fall back', () {
    expect(
      AppSettings.fromJson(const AppSettings(textScale: 2).toJson()).textScale,
      2,
    );
    expect(
      AppSettings.fromJson(<String, Object?>{'textScale': 9}).textScale,
      1,
    );
  });
}
