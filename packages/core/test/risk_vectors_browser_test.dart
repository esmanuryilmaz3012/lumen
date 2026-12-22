/// §16: "Aynı olay seti Android, iOS ve web'de aynı risk sonucunu üretir."
///
/// `risk_engine_test.dart` vektörleri Dart VM'de çalıştırır (Android ve iOS
/// aynı Dart kodunu yerel derlemeyle çalıştırır). Bu test **aynı** vektör
/// dosyasını tarayıcıda (JS ve wasm derlemesi, web) çalıştırır; dosya
/// kopyalanmaz, VM tarafından okunup tarayıcıya iletilir.
@TestOn('browser')
library;

import 'dart:convert';

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  test('risk vektörleri tarayıcıda da aynı sonucu verir', () async {
    final channel = spawnHybridUri('hybrid/read_vectors.dart');
    final raw = await channel.stream.first as String;
    final cases =
        (jsonDecode(raw) as Map<String, Object?>)['cases']! as List<Object?>;
    expect(cases, isNotEmpty);
    for (final c in cases.cast<Map<String, Object?>>()) {
      final expected = c['expected']! as Map<String, Object?>;
      final result = computeRisk(
        RiskInputs.fromJson(c['inputs']! as Map<String, Object?>),
        config: const RiskConfig().copyWith(
          trendEnabled: c['trendEnabled']! as bool,
        ),
      );
      final name = c['name'];
      expect(result.absence.score, expected['absence'], reason: '$name');
      if (expected['exam'] == null) {
        expect(result.exam.hasData, isFalse, reason: '$name');
      } else {
        expect(result.exam.score, expected['exam'], reason: '$name');
      }
      expect(result.meeting.score, expected['meeting'], reason: '$name');
      expect(result.scoreNumerator, expected['numerator'], reason: '$name');
      expect(result.scoreDenominator, expected['denominator'], reason: '$name');
      expect(result.overall.name, expected['overall'], reason: '$name');
    }
  });
}
