import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';

import 'traffic_light.dart';

/// Öğrencinin kendi ekranı için sade risk görünümü (§5.3, §7, ADR-019):
/// tek büyük trafik ışığı, renk kelimesi ve en önemli kısa açıklama.
///
/// Skor ve parametre ışıkları yoktur; onlar öğretmen, veli ve müdürün
/// gördüğü [StudentRiskView]'dadır.
class SimpleRiskView extends StatelessWidget {
  const SimpleRiskView({
    super.key,
    required this.status,
    required this.languageCode,
  });

  final StudentRiskStatus status;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    String t(String key) => translate(key, languageCode);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t(I18nKeys.simpleRiskTitle),
              style: text.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Center(
              child: TrafficLight(
                key: const Key('light-simple'),
                light: status.overall,
                languageCode: languageCode,
                size: TrafficLightSize.xlarge,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              t(status.primaryReasonKey),
              key: const Key('simple-reason'),
              style: text.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              t(I18nKeys.riskDisclaimer),
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
