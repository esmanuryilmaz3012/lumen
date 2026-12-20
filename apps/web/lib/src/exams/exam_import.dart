/// Toplu sınav içe aktarma: tablo satırlarını roster'daki öğrencilerle eşler
/// ve `exam_result` olaylarını hazırlar (mobil ile aynı biçim, ADR-018).
///
/// Ad eşleşmesi Türkçe büyük/küçük harf ve boşluk duyarsızdır. Eşleşmeyen ya
/// da birden çok öğrenciye uyan satırı öğretmen seçer; tahmin yapılmaz.
library;

import 'dart:math';

import 'package:lumen_core/lumen_core.dart';

/// Bir tablo satırının durumu.
enum ImportRowProblem {
  /// Sorun yok.
  none,

  /// Roster'da bu adda öğrenci yok; öğretmen seçmeli.
  unmatched,

  /// Birden çok öğrenci bu ada uyuyor; öğretmen seçmeli.
  ambiguous,

  /// Not boş: öğrenci sınava girmemiş sayılır, kayıt yazılmaz.
  empty,

  /// Not sayı değil ya da 0..en yüksek puan dışında.
  invalidScore,

  /// Aynı öğrenci başka bir satırda da var.
  duplicate,

  /// Öğretmen satırı içe aktarmadan çıkardı.
  excluded,
}

class ImportRow {
  ImportRow({
    required this.line,
    required this.name,
    required this.scoreText,
    required this.candidates,
    this.studentId,
  });

  /// Dosyadaki satır numarası (1'den).
  final int line;
  final String name;
  final String scoreText;

  /// Ada uyan öğrenciler (ambiguous için seçenekler).
  final List<String> candidates;

  /// Eşleşen ya da öğretmenin seçtiği öğrenci.
  String? studentId;

  /// Öğretmen bu satırı çıkardı.
  bool excluded = false;

  double? get score => parseScore(scoreText);
}

/// Satırlardan ad ve not sütunu.
class ImportTable {
  ImportTable({
    required this.header,
    required this.rows,
    required this.nameColumn,
    required this.scoreColumn,
  });

  /// Başlık satırı (yoksa `null`).
  final List<String>? header;
  final List<List<String>> rows;
  int nameColumn;
  int scoreColumn;

  int get width => [
    if (header != null) header!.length,
    for (final r in rows) r.length,
  ].fold(0, max);
}

/// `85`, `85,5`, `85.5` → sayı. Boş ya da sayı olmayan: `null`.
double? parseScore(String text) {
  final t = text.trim().replaceAll(',', '.');
  if (t.isEmpty) return null;
  return double.tryParse(t);
}

/// Başlıkta not ve ad sütununu gösteren sözcükler (tr, en, ar).
const _scoreWords = ['puan', 'not', 'score', 'grade', 'mark', 'درجة', 'الدرجة'];
const _nameWords = [
  'ad',
  'adı',
  'isim',
  'öğrenci',
  'ad soyad',
  'adı soyadı',
  'name',
  'student',
  'الاسم',
  'الطالب',
  'اسم',
];

/// Satırlara bakarak başlığı, ad ve not sütununu bulur. Başlıkta bilinen bir
/// sözcük varsa o sütun seçilir. Yoksa not sütunu: sıra numarası olmayan,
/// sayıların en çok olduğu sütunların en sağdaki; ad sütunu: sayı olmayan
/// metnin en çok olduğu sütun. Öğretmen önizlemede değiştirebilir.
ImportTable detectColumns(List<List<String>> all) {
  if (all.isEmpty) {
    return ImportTable(header: null, rows: [], nameColumn: 0, scoreColumn: 1);
  }
  final first = all.first;
  final hasHeader = first.every((c) => parseScore(c) == null);
  final rows = hasHeader ? all.sublist(1) : all;
  final width = all.map((r) => r.length).fold(0, max);
  String cell(List<String> r, int c) => c < r.length ? r[c] : '';
  int? headerColumn(List<String> words, {int? except}) {
    if (!hasHeader) return null;
    for (var c = 0; c < first.length; c++) {
      if (c != except && words.contains(normalizeName(first[c]))) return c;
    }
    return null;
  }

  // 1, 2, 3… diye giden sütun sıra numarasıdır, not değil.
  bool isSequence(int c) {
    final values = [for (final r in rows) parseScore(cell(r, c))];
    if (values.length < 2 || values.contains(null)) return false;
    for (var i = 1; i < values.length; i++) {
      if (values[i]! - values[i - 1]! != 1) return false;
    }
    return true;
  }

  var scoreCol = headerColumn(_scoreWords);
  if (scoreCol == null) {
    scoreCol = width > 1 ? width - 1 : 0;
    var best = -1;
    for (var c = 0; c < width; c++) {
      if (isSequence(c)) continue;
      final n = rows.where((r) => parseScore(cell(r, c)) != null).length;
      if (n >= best) {
        best = n;
        scoreCol = c;
      }
    }
  }
  var nameCol = headerColumn(_nameWords, except: scoreCol);
  if (nameCol == null) {
    nameCol = scoreCol == 0 && width > 1 ? 1 : 0;
    var best = -1;
    for (var c = 0; c < width; c++) {
      if (c == scoreCol) continue;
      final n = rows.where((r) {
        final v = cell(r, c);
        return v.trim().isNotEmpty && parseScore(v) == null;
      }).length;
      if (n > best) {
        best = n;
        nameCol = c;
      }
    }
  }
  return ImportTable(
    header: hasHeader ? first : null,
    rows: rows,
    nameColumn: nameCol!,
    scoreColumn: scoreCol!,
  );
}

/// Türkçe kurallarıyla küçük harf, tek boşluk: `  AYŞE  IŞIK ` → `ayşe ışık`.
String normalizeName(String s) {
  final lower = s
      .replaceAll('I', 'ı')
      .replaceAll('İ', 'i')
      .toLowerCase()
      .replaceAll('i̇', 'i'); // Unicode'un İ → i + nokta açılımı
  return lower.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).join(' ');
}

/// Satırları öğrencilerle eşler.
List<ImportRow> matchRows(ImportTable table, List<RosterMember> students) {
  final byName = <String, List<String>>{};
  for (final s in students) {
    (byName[normalizeName(s.displayName)] ??= []).add(s.id);
  }
  final out = <ImportRow>[];
  final offset = table.header == null ? 1 : 2;
  for (var i = 0; i < table.rows.length; i++) {
    final r = table.rows[i];
    String at(int c) => c < r.length ? r[c] : '';
    final name = at(table.nameColumn);
    final candidates = byName[normalizeName(name)] ?? const [];
    out.add(
      ImportRow(
        line: i + offset,
        name: name,
        scoreText: at(table.scoreColumn),
        candidates: candidates,
        studentId: candidates.length == 1 ? candidates.single : null,
      ),
    );
  }
  return out;
}

/// Satırın sorunu. [rows] yinelenen öğrenciyi bulmak için gerekir.
ImportRowProblem problemOf(
  ImportRow row,
  List<ImportRow> rows,
  double maxScore,
) {
  if (row.excluded) return ImportRowProblem.excluded;
  if (row.studentId == null) {
    return row.candidates.length > 1
        ? ImportRowProblem.ambiguous
        : ImportRowProblem.unmatched;
  }
  if (rows.where((r) => !r.excluded && r.studentId == row.studentId).length >
      1) {
    return ImportRowProblem.duplicate;
  }
  if (row.scoreText.trim().isEmpty) return ImportRowProblem.empty;
  final s = row.score;
  if (s == null || s < 0 || s > maxScore) return ImportRowProblem.invalidScore;
  return ImportRowProblem.none;
}

/// Kaydı durduran sorunlar: öğretmen düzeltmeli ya da satırı çıkarmalı.
bool blocksSave(ImportRowProblem p) =>
    p != ImportRowProblem.none &&
    p != ImportRowProblem.empty &&
    p != ImportRowProblem.excluded;

/// Yeni sınav kimliği (mobil ile aynı biçim).
String newExamId([Random? random]) {
  final r = random ?? Random.secure();
  return 'exam-${List.generate(8, (_) => r.nextInt(16).toRadixString(16)).join()}';
}

/// Kaydedilecek olaylar. Önce [blocksSave] ile denetlenmiş olmalı.
List<(String, Map<String, Object?>)> examEvents({
  required List<ImportRow> rows,
  required String examId,
  required String title,
  required String date,
  required double maxScore,
}) => [
  for (final r in rows)
    if (problemOf(r, rows, maxScore) == ImportRowProblem.none)
      (
        EventTypes.examResult,
        {
          'studentId': r.studentId,
          'examId': examId,
          'date': date,
          'score': r.score,
          'maxScore': maxScore,
          if (title.isNotEmpty) 'title': title,
        },
      ),
];

/// Doldurulacak şablon: sınıfın öğrenci adları ve boş not sütunu. `;` ayırıcı
/// ve BOM, Türkçe Excel'in dosyayı doğru açması içindir.
String templateCsv(
  List<RosterMember> students,
  String nameHeader,
  String scoreHeader,
) {
  String q(String s) => '"${s.replaceAll('"', '""')}"';
  return '\uFEFF${['${q(nameHeader)};${q(scoreHeader)}', for (final s in students) '${q(s.displayName)};'].join('\r\n')}\r\n';
}
