import 'risk_config.dart';
import 'risk_models.dart';

/// Trafik ışığı risk motoru (§7, ADR-008).
///
/// Girdi yalnızca [RiskInputs]'tur: devamsızlık, sınav ve veli görüşmesi.
RiskResult computeRisk(
  RiskInputs inputs, {
  RiskConfig config = const RiskConfig(),
}) {
  return RiskResult(
    absence: _absence(inputs, config),
    exam: _exam(inputs, config),
    meeting: _meeting(inputs, config),
  );
}

ParamScore _absence(RiskInputs i, RiskConfig c) {
  final base = i.absenceDays >= c.absenceRedFrom
      ? 2
      : i.absenceDays >= c.absenceYellowFrom
          ? 1
          : 0;
  final trend = c.trendEnabled && i.absenceLast2Weeks > i.absencePrev2Weeks;
  return ParamScore(
    parameter: RiskParameter.absence,
    hasData: true,
    baseScore: base,
    trendApplied: trend,
  );
}

ParamScore _exam(RiskInputs i, RiskConfig c) {
  final scores = i.examScores;
  if (scores.isEmpty) return const ParamScore.noData(RiskParameter.exam);

  final avg = examAverage(scores)!;
  final base = avg >= c.examGreenFrom
      ? 0
      : avg >= c.examYellowFrom
          ? 1
          : 2;

  var trend = false;
  if (c.trendEnabled && scores.length >= 2) {
    final previous = scores.sublist(0, scores.length - 1);
    final prevAvg = examAverage(previous)!;
    trend = (prevAvg - scores.last) > c.examDropThreshold;
  }
  return ParamScore(
    parameter: RiskParameter.exam,
    hasData: true,
    baseScore: base,
    trendApplied: trend,
  );
}

ParamScore _meeting(RiskInputs i, RiskConfig c) {
  final base = i.meetingCount >= c.meetingGreenFrom
      ? 0
      : i.meetingCount >= c.meetingYellowFrom
          ? 1
          : 2;
  return ParamScore(
    parameter: RiskParameter.meeting,
    hasData: true,
    baseScore: base,
    trendApplied: false,
  );
}

/// Sınav ortalaması (yüzde). Sınav yoksa `null`.
double? examAverage(List<double> scores) {
  if (scores.isEmpty) return null;
  return scores.reduce((a, b) => a + b) / scores.length;
}
