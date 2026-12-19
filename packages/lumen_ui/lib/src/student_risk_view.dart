import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';

import 'traffic_light.dart';

/// Öğrenci risk görünümü (ADR-018): büyük genel trafik ışığı ve risk skoru,
/// yanında devamsızlık, sınav ve veli görüşmesi için üç trafik ışığı, altında
/// kısa öneri metni.
///
/// Öğretmen, veli ve müdür bir öğrenciyi seçtiğinde aynı bileşen gösterilir.
class StudentRiskView extends StatelessWidget {
  const StudentRiskView({
    super.key,
    required this.status,
    required this.languageCode,
  });

  final StudentRiskStatus status;
  final String languageCode;

  String _t(String key, [Map<String, Object> params = const {}]) =>
      translate(key, languageCode, params: params);

  @override
  Widget build(BuildContext context) {
    final inputs = status.inputs;
    final avg = examAverage(inputs.examScores);
    final sep = localeFor(languageCode).decimalSeparator;
    final params = [
      TrafficLight(
        key: const Key('light-absence'),
        light: status.absenceLight,
        languageCode: languageCode,
        size: TrafficLightSize.medium,
        label: _t(I18nKeys.riskParamAbsence),
        value: _t(I18nKeys.riskValueAbsence, {'days': inputs.absenceDays}),
      ),
      TrafficLight(
        key: const Key('light-exam'),
        light: status.examLight,
        languageCode: languageCode,
        size: TrafficLightSize.medium,
        label: _t(I18nKeys.riskParamExam),
        value: avg == null
            ? null
            : _t(I18nKeys.riskValueExam, {
                'avg': avg.toStringAsFixed(1).replaceAll('.', sep),
              }),
      ),
      TrafficLight(
        key: const Key('light-meeting'),
        light: status.meetingLight,
        languageCode: languageCode,
        size: TrafficLightSize.medium,
        label: _t(I18nKeys.riskParamMeeting),
        value: _t(I18nKeys.riskValueMeeting, {'count': inputs.meetingCount}),
      ),
    ];
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _t(I18nKeys.riskStatusTitle),
              style: text.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Center(
              child: TrafficLight(
                key: const Key('light-overall'),
                light: status.overall,
                languageCode: languageCode,
                label: _t(I18nKeys.riskOverall),
                value: _t(I18nKeys.riskScore, {
                  'score': status.scoreText(languageCode),
                }),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final p in params) Expanded(child: p)],
            ),
            const SizedBox(height: 16),
            for (final key in status.reasonKeys)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(child: Text(_t(key), style: text.bodyLarge)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              _t(I18nKeys.riskDisclaimer),
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
