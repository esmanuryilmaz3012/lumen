import 'dart:convert';
import 'dart:io';

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  final vectors =
      jsonDecode(File('test/vectors/risk_vectors.json').readAsStringSync())
          as Map<String, Object?>;

  group('risk vektörleri', () {
    for (final raw in vectors['cases']! as List<Object?>) {
      final c = raw! as Map<String, Object?>;
      final expected = c['expected']! as Map<String, Object?>;
      test(c['name'], () {
        final config = const RiskConfig().copyWith(
          trendEnabled: c['trendEnabled']! as bool,
        );
        final result = computeRisk(
          RiskInputs.fromJson(c['inputs']! as Map<String, Object?>),
          config: config,
        );

        expect(result.absence.score, expected['absence'],
            reason: 'devamsızlık');
        if (expected['exam'] == null) {
          expect(result.exam.hasData, isFalse, reason: 'sınav verisi yok');
        } else {
          expect(result.exam.score, expected['exam'], reason: 'sınav');
        }
        expect(result.meeting.score, expected['meeting'], reason: 'görüşme');
        expect(result.scoreNumerator, expected['numerator'], reason: 'pay');
        expect(result.scoreDenominator, expected['denominator'],
            reason: 'payda');
        expect(result.overall.name, expected['overall'], reason: 'genel ışık');
      });
    }
  });

  group('genel skor sınırları (0,5 ve 1,5)', () {
    for (final raw in vectors['overallThresholds']! as List<Object?>) {
      final t = raw! as Map<String, Object?>;
      final score = (t['score']! as num).toDouble();
      test('$score → ${t['overall']}', () {
        expect(classifyOverall(score).name, t['overall']);
      });
    }

    test('kesirli sınıflandırma ondalıklı ile tutarlı', () {
      for (var den = 2; den <= 3; den++) {
        for (var num = 0; num <= 2 * den; num++) {
          expect(
            classifyFraction(num, den),
            classifyOverall(num / den),
            reason: '$num/$den',
          );
        }
      }
    });
  });

  group('RiskConfig (risk.json)', () {
    test('varsayılanlar §7 ile aynı ve JSON gidiş-dönüşü korunur', () {
      const config = RiskConfig();
      final roundTrip = RiskConfig.fromJson(
        jsonDecode(jsonEncode(config.toJson())) as Map<String, Object?>,
      );
      expect(roundTrip.toJson(), config.toJson());
      expect(config.absenceAllowanceDays, 30);
      expect(config.trendEnabled, isTrue);
    });

    test('trend risk.json içinde kapatılabilir', () {
      final config = RiskConfig.parse('{"trend": {"enabled": false}}');
      expect(config.trendEnabled, isFalse);
      expect(config.absenceRedFrom, 21);
    });
  });

  test('sınav ortalaması', () {
    expect(examAverage([]), isNull);
    expect(examAverage([60, 80]), 70);
  });
}
