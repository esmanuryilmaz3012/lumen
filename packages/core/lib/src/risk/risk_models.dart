import 'package:meta/meta.dart';

/// Trafik ışığı. Sıra önemlidir: indeks, puanın kendisidir (0, 1, 2).
enum Light {
  green,
  yellow,
  red;

  int get points => index;

  static Light fromPoints(int points) => Light.values[points.clamp(0, 2)];

  /// Daha kötü olanı döner.
  Light worst(Light other) => index >= other.index ? this : other;
}

/// Risk motorunun üç parametresi. Başka parametre yoktur (ADR-008).
enum RiskParameter { absence, exam, meeting }

/// Risk motorunun girdileri.
///
/// **Yalnızca üç parametre** taşır: devamsızlık, sınav ve veli görüşmesi.
/// Kimlik, demografi veya bölge bilgisi bu sınıfa eklenmez (ADR-008).
@immutable
class RiskInputs {
  const RiskInputs({
    required this.absenceDays,
    this.absenceLast2Weeks = 0,
    this.absencePrev2Weeks = 0,
    this.examScores = const [],
    required this.meetingCount,
  });

  factory RiskInputs.fromJson(Map<String, Object?> json) => RiskInputs(
        absenceDays: json['absenceDays'] as int,
        absenceLast2Weeks: (json['absenceLast2Weeks'] as int?) ?? 0,
        absencePrev2Weeks: (json['absencePrev2Weeks'] as int?) ?? 0,
        examScores: [
          for (final s in (json['examScores'] as List<Object?>? ?? const []))
            (s as num).toDouble(),
        ],
        meetingCount: json['meetingCount'] as int,
      );

  /// Dönem içi devamsız gün sayısı.
  final int absenceDays;

  /// Son 14 gündeki devamsız gün sayısı (trend için).
  final int absenceLast2Weeks;

  /// Ondan önceki 14 gündeki devamsız gün sayısı (trend için).
  final int absencePrev2Weeks;

  /// Sınav notları (yüzde), kronolojik sırada. Boşsa "sınav yok".
  final List<double> examScores;

  /// Dönem içi veli görüşme sayısı.
  final int meetingCount;

  Map<String, Object?> toJson() => {
        'absenceDays': absenceDays,
        'absenceLast2Weeks': absenceLast2Weeks,
        'absencePrev2Weeks': absencePrev2Weeks,
        'examScores': examScores,
        'meetingCount': meetingCount,
      };
}

/// Tek bir parametrenin puanı.
@immutable
class ParamScore {
  const ParamScore({
    required this.parameter,
    required this.hasData,
    required this.baseScore,
    required this.trendApplied,
  });

  /// Veri olmayan parametre (ör. henüz sınav yok). Ortalamaya katılmaz.
  const ParamScore.noData(this.parameter)
      : hasData = false,
        baseScore = 0,
        trendApplied = false;

  final RiskParameter parameter;
  final bool hasData;

  /// Eşiklerden gelen ham puan (0–2).
  final int baseScore;

  /// Trend düzeltmesi (+1) uygulandı mı?
  final bool trendApplied;

  /// Trend dahil puan, en fazla 2.
  int get score => (baseScore + (trendApplied ? 1 : 0)).clamp(0, 2);

  Light get light => Light.fromPoints(score);
}

/// Bir öğrencinin risk sonucu. Skor kesir olarak tutulur; böylece 0,5 ve 1,5
/// sınırlarında kayan nokta hatası oluşmaz (ADR-008).
@immutable
class RiskResult {
  const RiskResult({
    required this.absence,
    required this.exam,
    required this.meeting,
  });

  final ParamScore absence;
  final ParamScore exam;
  final ParamScore meeting;

  List<ParamScore> get parameters => [absence, exam, meeting];

  List<ParamScore> get _withData => [
        for (final p in parameters)
          if (p.hasData) p,
      ];

  /// Skorun payı: veri olan parametrelerin puan toplamı.
  int get scoreNumerator => _withData.fold(0, (sum, p) => sum + p.score);

  /// Skorun paydası: veri olan parametre sayısı (2 veya 3).
  int get scoreDenominator => _withData.length;

  double get score => scoreNumerator / scoreDenominator;

  /// Genel ışık; tam sayı aritmetiğiyle sınıflandırılır.
  Light get overall => classifyFraction(scoreNumerator, scoreDenominator);
}

/// `pay / payda` skorunu sınıflandırır: < 0,5 yeşil, < 1,5 sarı, aksi kırmızı.
Light classifyFraction(int numerator, int denominator) {
  if (denominator <= 0) {
    throw ArgumentError.value(denominator, 'denominator', 'pozitif olmalı');
  }
  if (2 * numerator < denominator) return Light.green;
  if (2 * numerator < 3 * denominator) return Light.yellow;
  return Light.red;
}

/// Ondalık skoru sınıflandırır. Sınır testleri (0,5 ve 1,5) için doğrudan kullanılır.
Light classifyOverall(double score) {
  if (score < 0.5) return Light.green;
  if (score < 1.5) return Light.yellow;
  return Light.red;
}
