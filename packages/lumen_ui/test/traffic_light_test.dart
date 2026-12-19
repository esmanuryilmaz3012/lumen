import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';
import 'package:material_ui/material_ui.dart';

Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

/// Yanan ve sönük lambalar, anahtarlarından.
Set<String> lamps(WidgetTester tester, {required bool on}) => {
  for (final l in Light.values)
    if (find
        .byKey(Key('lamp-${l.name}-${on ? 'on' : 'off'}'))
        .evaluate()
        .isNotEmpty)
      l.name,
};

void main() {
  for (final light in Light.values) {
    testWidgets('${light.name}: yalnızca o lamba yanar, kelime yazar', (
      tester,
    ) async {
      await pump(
        tester,
        TrafficLight(light: light, languageCode: 'tr', value: 'Skor: 1,00'),
      );
      expect(lamps(tester, on: true), {light.name});
      expect(lamps(tester, on: false), hasLength(2));
      expect(find.text(lightWord(light, 'tr')), findsOneWidget);

      // Yanan lamba parlak renkte ve ışımalı; sönükler soluk ve ışımasız.
      final on = tester.widget<Container>(
        find.byKey(Key('lamp-${light.name}-on')),
      );
      final deco = on.decoration! as BoxDecoration;
      expect(deco.color, LumenLightColors.lamp(light));
      expect(deco.boxShadow, isNotEmpty);
    });
  }

  testWidgets('sıra yukarıdan aşağı kırmızı, sarı, yeşil', (tester) async {
    await pump(
      tester,
      const TrafficLight(light: Light.green, languageCode: 'tr'),
    );
    double y(String key) => tester.getCenter(find.byKey(Key(key))).dy;
    expect(y('lamp-red-off'), lessThan(y('lamp-yellow-off')));
    expect(y('lamp-yellow-off'), lessThan(y('lamp-green-on')));
  });

  testWidgets('veri yoksa hiçbir lamba yanmaz', (tester) async {
    await pump(tester, const TrafficLight(light: null, languageCode: 'en'));
    expect(lamps(tester, on: true), isEmpty);
    expect(find.text('NO DATA'), findsOneWidget);
  });

  testWidgets('ekran okuyucu rengi ve değeri söyler', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      const TrafficLight(
        light: Light.red,
        languageCode: 'tr',
        label: 'Devamsızlık',
        value: '25 gün',
      ),
    );
    expect(
      find.bySemanticsLabel('Devamsızlık, KIRMIZI, 25 gün'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('öğrenci risk görünümü: genel ışık, skor, üç parametre ışığı', (
    tester,
  ) async {
    final status = evaluateStudent(
      's1',
      const RiskInputs(absenceDays: 14, examScores: [60, 65], meetingCount: 3),
    );
    await pump(tester, StudentRiskView(status: status, languageCode: 'tr'));

    Set<String> litIn(String key) => {
      for (final l in Light.values)
        if (find
            .descendant(
              of: find.byKey(Key(key)),
              matching: find.byKey(Key('lamp-${l.name}-on')),
            )
            .evaluate()
            .isNotEmpty)
          l.name,
    };
    expect(litIn('light-absence'), {Light.yellow.name});
    expect(litIn('light-exam'), {Light.yellow.name});
    expect(litIn('light-meeting'), {Light.red.name});
    expect(litIn('light-overall'), {status.overall.name});

    expect(find.text('Skor: ${status.scoreText('tr')}'), findsOneWidget);
    expect(find.text('14 gün'), findsOneWidget);
    expect(find.text('ort. 62,5'), findsOneWidget);
    expect(find.text('3 görüşme'), findsOneWidget);
    expect(
      find.text('Bu bir öneridir; son karar öğretmenindir.'),
      findsOneWidget,
    );
  });

  testWidgets('sınav yoksa sınav ışığı yanmaz, "VERİ YOK" yazar', (
    tester,
  ) async {
    final status = evaluateStudent(
      's1',
      const RiskInputs(absenceDays: 0, meetingCount: 10),
    );
    await pump(tester, StudentRiskView(status: status, languageCode: 'tr'));
    expect(
      find.descendant(
        of: find.byKey(const Key('light-exam')),
        matching: find.text('VERİ YOK'),
      ),
      findsOneWidget,
    );
    expect(find.text('Henüz sınav yok'), findsOneWidget);
  });
}
