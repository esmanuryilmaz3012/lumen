import 'dart:convert';

import 'package:meta/meta.dart';

/// `risk.json` yapılandırması. Varsayılanlar spesifikasyon §7'dir.
@immutable
class RiskConfig {
  const RiskConfig({
    this.absenceAllowanceDays = 30,
    this.absenceYellowFrom = 11,
    this.absenceRedFrom = 21,
    this.examGreenFrom = 75,
    this.examYellowFrom = 50,
    this.meetingGreenFrom = 10,
    this.meetingYellowFrom = 5,
    this.trendEnabled = true,
    this.examDropThreshold = 10,
  });

  factory RiskConfig.fromJson(Map<String, Object?> json) {
    const d = RiskConfig();
    final absence = (json['absence'] as Map<String, Object?>?) ?? const {};
    final exam = (json['exam'] as Map<String, Object?>?) ?? const {};
    final meeting = (json['meeting'] as Map<String, Object?>?) ?? const {};
    final trend = (json['trend'] as Map<String, Object?>?) ?? const {};
    return RiskConfig(
      absenceAllowanceDays:
          (absence['allowanceDays'] as int?) ?? d.absenceAllowanceDays,
      absenceYellowFrom: (absence['yellowFrom'] as int?) ?? d.absenceYellowFrom,
      absenceRedFrom: (absence['redFrom'] as int?) ?? d.absenceRedFrom,
      examGreenFrom: (exam['greenFrom'] as num?)?.toDouble() ?? d.examGreenFrom,
      examYellowFrom:
          (exam['yellowFrom'] as num?)?.toDouble() ?? d.examYellowFrom,
      meetingGreenFrom: (meeting['greenFrom'] as int?) ?? d.meetingGreenFrom,
      meetingYellowFrom: (meeting['yellowFrom'] as int?) ?? d.meetingYellowFrom,
      trendEnabled: (trend['enabled'] as bool?) ?? d.trendEnabled,
      examDropThreshold: (trend['examDropThreshold'] as num?)?.toDouble() ??
          d.examDropThreshold,
    );
  }

  factory RiskConfig.parse(String source) =>
      RiskConfig.fromJson(jsonDecode(source) as Map<String, Object?>);

  /// Dönem devamsızlık hakkı (gün).
  final int absenceAllowanceDays;

  /// Bu gün sayısından itibaren sarı.
  final int absenceYellowFrom;

  /// Bu gün sayısından itibaren kırmızı.
  final int absenceRedFrom;

  /// Bu ortalamadan itibaren yeşil.
  final double examGreenFrom;

  /// Bu ortalamadan itibaren sarı; altı kırmızı.
  final double examYellowFrom;

  /// Bu görüşme sayısından itibaren yeşil.
  final int meetingGreenFrom;

  /// Bu görüşme sayısından itibaren sarı; altı kırmızı.
  final int meetingYellowFrom;

  /// Trend düzeltmesi açık mı?
  final bool trendEnabled;

  /// Son sınav, önceki ortalamadan bu kadardan **fazla** düşükse trend +1.
  final double examDropThreshold;

  RiskConfig copyWith({bool? trendEnabled}) => RiskConfig(
        absenceAllowanceDays: absenceAllowanceDays,
        absenceYellowFrom: absenceYellowFrom,
        absenceRedFrom: absenceRedFrom,
        examGreenFrom: examGreenFrom,
        examYellowFrom: examYellowFrom,
        meetingGreenFrom: meetingGreenFrom,
        meetingYellowFrom: meetingYellowFrom,
        trendEnabled: trendEnabled ?? this.trendEnabled,
        examDropThreshold: examDropThreshold,
      );

  Map<String, Object?> toJson() => {
        'absence': {
          'allowanceDays': absenceAllowanceDays,
          'yellowFrom': absenceYellowFrom,
          'redFrom': absenceRedFrom,
        },
        'exam': {'greenFrom': examGreenFrom, 'yellowFrom': examYellowFrom},
        'meeting': {
          'greenFrom': meetingGreenFrom,
          'yellowFrom': meetingYellowFrom
        },
        'trend': {
          'enabled': trendEnabled,
          'examDropThreshold': examDropThreshold,
        },
      };
}
