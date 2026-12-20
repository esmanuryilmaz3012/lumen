import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';
import 'package:material_ui/material_ui.dart';

Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  testWidgets('öğrenci: tek büyük ışık, en önemli neden; skor ve parametre '
      'ışığı yok', (tester) async {
    final status = evaluateStudent(
      's1',
      const RiskInputs(absenceDays: 24, examScores: [60, 65], meetingCount: 3),
    );
    await pump(tester, SimpleRiskView(status: status, languageCode: 'tr'));

    expect(find.byKey(Key('lamp-${status.overall.name}-on')), findsOneWidget);
    expect(find.byKey(const Key('lamp-red-on')), findsOneWidget);
    expect(find.text(lightWord(Light.red, 'tr')), findsOneWidget);
    expect(find.text(translate(status.primaryReasonKey, 'tr')), findsOneWidget);
    expect(status.primaryReasonKey, I18nKeys.reasonAbsenceHigh);
    // Skor ve parametre ışıkları öğrenci ekranında yok.
    expect(find.byKey(const Key('light-absence')), findsNothing);
    expect(find.byKey(const Key('light-exam')), findsNothing);
    expect(find.byKey(const Key('light-meeting')), findsNothing);
    expect(find.textContaining('Skor'), findsNothing);
    expect(find.text(translate(I18nKeys.riskDisclaimer, 'tr')), findsOneWidget);
    // Büyük boy lamba.
    final lamp = tester.getSize(find.byKey(const Key('lamp-red-on')));
    expect(lamp.width, TrafficLightSize.xlarge.lamp);
  });

  testWidgets('kaynak etiketi: "Kaynak: Şablon"', (tester) async {
    await pump(
      tester,
      const ExplainedText(
        text: 'Bu dönem 3 gün devamsızlık var.',
        source: OutputSource.template,
        languageCode: 'tr',
      ),
    );
    expect(find.text('Bu dönem 3 gün devamsızlık var.'), findsOneWidget);
    expect(find.byKey(const Key('source-template')), findsOneWidget);
    expect(find.text('Kaynak: Şablon'), findsOneWidget);
  });

  testWidgets('kaynak etiketi model kaynaklarını da adlandırır', (
    tester,
  ) async {
    for (final (s, word) in [
      (OutputSource.hubModel, 'Hub modeli'),
      (OutputSource.deviceModel, 'Cihaz modeli'),
      (OutputSource.cloud, 'Bulut'),
    ]) {
      await pump(tester, SourceLabel(source: s, languageCode: 'tr'));
      expect(find.text('Kaynak: $word'), findsOneWidget);
    }
    await pump(
      tester,
      const SourceLabel(source: OutputSource.template, languageCode: 'ar'),
    );
    // Arapçada parametre yön yalıtımıyla (FSI/PDI) sarılır.
    expect(find.text('المصدر: \u2068قالب\u2069'), findsOneWidget);
  });
}
