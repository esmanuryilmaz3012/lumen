/// Sınıf raporu: A4, yazdırılabilir HTML (ADR-033). Tarayıcının yazdırma
/// penceresinde "PDF olarak kaydet" ile PDF'e çevrilir; Arapça şekillendirme
/// ve sağdan sola düzeni tarayıcı yapar.
///
/// Ekrandaki tabloyla aynı veri: core risk motoru, üç ışık + genel ışık, skor,
/// nedenler. Işık rengi yalnızca renk değildir, kelimesi de yazılır (§10).
library;

import 'package:lumen_core/lumen_core.dart';

import '../class_overview.dart';

/// Rapor girdisi.
class ClassReport {
  const ClassReport({
    required this.schoolName,
    required this.className,
    required this.teacherName,
    required this.term,
    required this.today,
    required this.rows,
    required this.languageCode,
    required this.fontBaseUrl,
  });

  final String schoolName;
  final String className;
  final String teacherName;
  final Term term;
  final DateTime today;
  final List<StudentRow> rows;
  final String languageCode;

  /// Uygulamayla gelen yazı tiplerinin adresi (çevrimdışı da çalışır).
  final String fontBaseUrl;
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

/// Kullanıcı verisi yazı yönünden yalıtılır (ör. Arapça raporda "3-A").
String _bdi(String s) => '<bdi>${_esc(s)}</bdi>';

const _lightColors = {
  Light.green: '#2e7d32',
  Light.yellow: '#f9a825',
  Light.red: '#c62828',
};

String classReportHtml(ClassReport r) {
  final code = r.languageCode;
  final loc = localeFor(code);
  String t(String key, [Map<String, Object> p = const {}]) =>
      translate(key, code, params: p);
  // Veri yoksa (ör. henüz sınav yok) lamba yanmaz; "veri yok" yazılır.
  String light(Light? l, [String? value]) {
    final word = l == null ? t(I18nKeys.riskValueNoData) : lightWord(l, code);
    final color = l == null ? '#fff' : _lightColors[l];
    return '<span class="light"><span class="dot" style="background:'
        '$color"></span><b>${_esc(word)}</b></span>'
        '${value == null ? '' : '<br><small>${_esc(value)}</small>'}';
  }

  String average(double v) =>
      v.toStringAsFixed(1).replaceAll('.', loc.decimalSeparator);
  // Ekrandaki gibi GG.AA.YYYY.
  String day(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return _bdi('${two(d.day)}.${two(d.month)}.${d.year}');
  }

  final counts = {
    for (final l in Light.values)
      l: r.rows.where((x) => x.status.overall == l).length,
  };
  final body = StringBuffer();
  for (final row in r.rows) {
    final s = row.status;
    final avg = row.examAverage;
    body.write(
      '<tr>'
      '<td>${_bdi(row.member.displayName)}</td>'
      '<td>${light(s.absenceLight, t(WebKeys.absenceDays, {'days': s.inputs.absenceDays}))}</td>'
      '<td>${light(s.examLight, avg == null ? null : t(WebKeys.examAverage, {'average': average(avg)}))}</td>'
      '<td>${light(s.meetingLight, t(WebKeys.meetingCount, {'count': s.inputs.meetingCount}))}</td>'
      '<td>${light(s.overall)}</td>'
      '<td>${_esc(s.scoreText(code))}</td>'
      '<td>${[for (final k in s.reasonKeys) _esc(t(k))].join('<br>')}</td>'
      '</tr>',
    );
  }
  final f = r.fontBaseUrl;
  return '''<!DOCTYPE html>
<html lang="${loc.code}" dir="${loc.isRtl ? 'rtl' : 'ltr'}">
<head>
<meta charset="utf-8">
<title>${_esc(t(WebKeys.reportTitle))} - ${_esc(r.className)}</title>
<style>
@font-face { font-family: LumenSans; src: url("${f}NotoSans-Regular.ttf"); }
@font-face { font-family: LumenSans; font-weight: 700; src: url("${f}NotoSans-Bold.ttf"); }
@font-face { font-family: LumenArabic; src: url("${f}NotoSansArabic-Regular.ttf"); }
@font-face { font-family: LumenArabic; font-weight: 700; src: url("${f}NotoSansArabic-Bold.ttf"); }
@page { size: A4 landscape; margin: 12mm; }
* { -webkit-print-color-adjust: exact; print-color-adjust: exact; }
body { font-family: ${loc.isRtl ? 'LumenArabic, LumenSans' : 'LumenSans, LumenArabic'}, sans-serif; font-size: 10pt; color: #000; margin: 0; }
h1 { font-size: 16pt; margin: 0 0 4pt; }
.meta { margin: 0 0 8pt; }
table { width: 100%; border-collapse: collapse; }
thead { display: table-header-group; }
tr { page-break-inside: avoid; }
th, td { border: 1px solid #777; padding: 4pt; vertical-align: top; text-align: start; }
th { background: #eee; }
.light { white-space: nowrap; }
.dot { display: inline-block; width: 9pt; height: 9pt; border-radius: 50%; margin-inline-end: 4pt; vertical-align: middle; border: 1px solid #000; }
.note { margin-top: 8pt; font-size: 9pt; }
</style>
</head>
<body>
<h1>${_esc(t(WebKeys.reportTitle))}: ${_bdi(r.className)}</h1>
<p class="meta">${_bdi(r.schoolName)} · ${_esc(t(WebKeys.reportTeacher))}: ${_bdi(r.teacherName)}<br>
${_esc(t(WebKeys.reportTerm))}: ${day(r.term.start)} – ${day(r.term.end)} · ${_esc(t(WebKeys.reportDate))}: ${day(r.today)}<br>
${_esc(t(WebKeys.reportCounts, {'students': r.rows.length, 'red': counts[Light.red]!, 'yellow': counts[Light.yellow]!, 'green': counts[Light.green]!}))}</p>
<table>
<thead><tr>
<th>${_esc(t(WebKeys.colStudent))}</th>
<th>${_esc(t(I18nKeys.riskParamAbsence))}</th>
<th>${_esc(t(I18nKeys.riskParamExam))}</th>
<th>${_esc(t(I18nKeys.riskParamMeeting))}</th>
<th>${_esc(t(WebKeys.colOverall))}</th>
<th>${_esc(t(WebKeys.colScore))}</th>
<th>${_esc(t(WebKeys.colReason))}</th>
</tr></thead>
<tbody>
$body</tbody>
</table>
<p class="note">${_esc(t(I18nKeys.riskDisclaimer))}<br>${_esc(t(WebKeys.reportPrivacy))}</p>
</body>
</html>
''';
}
