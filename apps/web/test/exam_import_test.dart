// Toplu sınav içe aktarma: CSV/Excel okuma, ad eşleştirme, olay üretimi;
// sınıf raporu HTML'i.
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_web/src/class_overview.dart';
import 'package:lumen_web/src/exams/exam_import.dart';
import 'package:lumen_web/src/exams/table_file.dart';
import 'package:lumen_web/src/report/class_report.dart';

/// En küçük geçerli .xlsx: paylaşılan metin + sayı + satır içi metin.
List<int> tinyXlsx() {
  String x(String s) => '<?xml version="1.0" encoding="UTF-8"?>$s';
  final files = {
    'xl/workbook.xml': x(
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="Notlar" sheetId="1" r:id="rId7"/></sheets></workbook>',
    ),
    'xl/_rels/workbook.xml.rels': x(
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId7" Type="worksheet" Target="worksheets/notlar.xml"/>'
      '</Relationships>',
    ),
    'xl/sharedStrings.xml': x(
      '<sst><si><t>Öğrenci</t></si><si><t>Puan</t></si>'
      '<si><r><t>Ali </t></r><r><t>KAYA</t></r></si></sst>',
    ),
    'xl/worksheets/notlar.xml': x(
      '<worksheet><sheetData>'
      '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c></row>'
      '<row r="2"><c r="A2" t="s"><v>2</v></c><c r="B2"><v>84.999999999999</v></c></row>'
      '<row r="4"><c r="A4" t="inlineStr"><is><t>İrem Işık</t></is></c>'
      '<c r="C4"><v>70.5</v></c></row>'
      '</sheetData></worksheet>',
    ),
  };
  final archive = Archive();
  for (final e in files.entries) {
    archive.add(ArchiveFile.bytes(e.key, utf8.encode(e.value)));
  }
  return ZipEncoder().encodeBytes(archive);
}

RosterMember student(String id, String name) =>
    RosterMember(id: id, role: MemberRole.student, displayName: name);

void main() {
  group('CSV', () {
    test('Türkçe Excel: noktalı virgül, BOM, tırnak ve satır sonu', () {
      final bytes = utf8.encode(
        '\uFEFFÖğrenci;Not\r\n"Kaya; Ali";85\r\n"Çok\nsatırlı";"7""0"\r\n\r\n',
      );
      expect(readTableFile(bytes), [
        ['Öğrenci', 'Not'],
        ['Kaya; Ali', '85'],
        ['Çok\nsatırlı', '7"0'],
      ]);
    });

    test('virgül ve sekme ayırıcı', () {
      expect(parseCsv('a,b\n1,2'), [
        ['a', 'b'],
        ['1', '2'],
      ]);
      expect(parseCsv('a\tb\n1\t2'), [
        ['a', 'b'],
        ['1', '2'],
      ]);
    });

    test('UTF-8 değilse Windows-1254 (eski Excel)', () {
      // "Şule Ağ;90" Windows-1254'te.
      final bytes = [
        0xDE,
        0x75,
        0x6C,
        0x65,
        0x20,
        0x41,
        0xF0,
        0x3B,
        0x39,
        0x30,
      ];
      expect(readTableFile(bytes), [
        ['Şule Ağ', '90'],
      ]);
    });
  });

  group('Excel', () {
    test('ilk sayfa, paylaşılan ve satır içi metin, boş hücreler', () {
      expect(readTableFile(tinyXlsx()), [
        ['Öğrenci', 'Puan'],
        ['Ali KAYA', '85'],
        ['İrem Işık', '', '70.5'],
      ]);
    });

    test('bozuk zip okunamaz', () {
      expect(
        () => readTableFile([0x50, 0x4B, 0x03, 0x04, 1, 2, 3]),
        throwsA(isA<TableFileError>()),
      );
    });
  });

  group('eşleştirme', () {
    final students = [
      student('s1', 'Ali Kaya'),
      student('s2', 'İrem Işık'),
      student('s3', 'Deniz Su'),
      student('s4', 'Deniz Su'),
      student('s5', 'Ece Tan'),
    ];

    test('başlık ve sütunlar bulunur; Türkçe harf ve boşluk duyarsız', () {
      final table = detectColumns([
        ['Sıra', 'Ad Soyad', 'Puan'],
        ['1', '  ALİ   kaya ', '85,5'],
        ['2', 'irem ışık', '101'],
        ['3', 'Deniz Su', '70'],
        ['4', 'Bilinmeyen Kişi', '60'],
        ['5', 'Ece Tan', ''],
        ['6', 'ali kaya', '40'],
      ]);
      expect(table.header, isNotNull);
      expect(table.nameColumn, 1);
      expect(table.scoreColumn, 2);
      final rows = matchRows(table, students);
      List<ImportRowProblem> problems() => [
        for (final r in rows) problemOf(r, rows, 100),
      ];
      expect(rows.first.line, 2);
      expect(rows.first.score, 85.5);
      expect(problems(), [
        ImportRowProblem.duplicate,
        ImportRowProblem.invalidScore,
        ImportRowProblem.ambiguous,
        ImportRowProblem.unmatched,
        ImportRowProblem.empty,
        ImportRowProblem.duplicate,
      ]);
      expect(rows[2].candidates, ['s3', 's4']);

      // Öğretmen düzeltir: yineleneni çıkarır, belirsizi seçer, bilinmeyeni
      // çıkarır, aralık dışını çıkarır.
      rows[5].excluded = true;
      rows[2].studentId = 's4';
      rows[3].excluded = true;
      rows[1].excluded = true;
      expect(problems().where(blocksSave), isEmpty);

      final events = examEvents(
        rows: rows,
        examId: 'exam-0123abcd',
        title: '1. Yazılı',
        date: '2026-11-20',
        maxScore: 100,
      );
      expect([for (final (_, d) in events) d['studentId']], ['s1', 's4']);
      expect(events.first.$2, {
        'studentId': 's1',
        'examId': 'exam-0123abcd',
        'date': '2026-11-20',
        'score': 85.5,
        'maxScore': 100.0,
        'title': '1. Yazılı',
      });
    });

    test('başlıksız dosya', () {
      final t = detectColumns([
        ['Ali Kaya', '90'],
        ['Ece Tan', '80'],
      ]);
      expect(t.header, isNull);
      expect(matchRows(t, students).first.line, 1);
    });

    test('sınav kimliği mobil ile aynı biçim', () {
      expect(newExamId(), matches(RegExp(r'^exam-[0-9a-f]{8}$')));
    });

    test('şablon: BOM, noktalı virgül ve öğrenci adları', () {
      final csv = templateCsv(students.take(2).toList(), 'Öğrenci', 'Not');
      expect(csv, startsWith('\uFEFF"Öğrenci";"Not"\r\n"Ali Kaya";\r\n'));
      final back = matchRows(
        detectColumns(readTableFile(utf8.encode(csv))),
        students,
      );
      expect([for (final r in back) r.studentId], ['s1', 's2']);
    });
  });

  group('sınıf raporu', () {
    final log = EventLog();
    final w = EventWriter(deviceId: 't');
    for (var i = 0; i < 25; i++) {
      log.add(
        w.create(EventTypes.attendance, {
          'studentId': 's1',
          'date': formatDay(DateTime.utc(2026, 10, 1).add(Duration(days: i))),
          'status': 'absent',
        }),
      );
    }
    final roster = Roster(
      classId: 'c1',
      version: 1,
      issuedAt: '2026-09-01T00:00:00Z',
      members: [student('s1', '<b>Ali</b> Kaya'), student('s2', 'İrem Işık')],
    );
    final today = DateTime.utc(2026, 12, 18);
    ClassReport report(String code) => ClassReport(
      schoolName: 'Deneme Okulu',
      className: '3-A',
      teacherName: 'Ayşe Öğretmen',
      term: termFor(today),
      today: today,
      rows: classRiskRows(roster, log, asOf: today),
      languageCode: code,
      fontBaseUrl: 'https://hub.test/assets/assets/fonts/',
    );

    test('ışık kelimesi, kaçırılmış kullanıcı verisi, uyarılar', () {
      final html = classReportHtml(report('tr'));
      expect(html, contains('dir="ltr"'));
      expect(html, contains('<bdi>&lt;b&gt;Ali&lt;/b&gt; Kaya</bdi>'));
      expect(html, isNot(contains('<b>Ali</b>')));
      expect(html, contains('KIRMIZI'));
      expect(html, contains(translate(I18nKeys.riskDisclaimer, 'tr')));
      expect(html, contains(translate(WebKeys.reportPrivacy, 'tr')));
      expect(html, contains('https://hub.test/assets/assets/fonts/NotoSans'));
      expect(html, contains('2 öğrenci'));
      expect(html, contains('<bdi>18.12.2026</bdi>'));
    });

    test('Arapça rapor sağdan sola', () {
      final html = classReportHtml(report('ar'));
      expect(html, contains('dir="rtl"'));
      expect(html, contains('lang="ar"'));
      expect(html, contains(lightWord(Light.red, 'ar')));
      expect(html, contains('<bdi>3-A</bdi>'));
    });
  });
}
