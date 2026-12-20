/// Sınavlar sekmesi: girilmiş sınavlar ve toplu içe aktarma (CSV, Excel).
///
/// Notlar `exam_result` olayı olarak yazılır (mobil ile aynı biçim), olay
/// kurallarıyla denetlenir ve sonraki eşitlemede hub'a gider.
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/web_access.dart';
import '../class_overview.dart';
import '../exams/exam_import.dart';
import '../exams/table_file.dart';
import '../i18n.dart';
import 'common.dart';

class ExamsTab extends StatelessWidget {
  const ExamsTab({super.key, required this.roster, required this.classId});

  final Roster roster;
  final String classId;

  String _number(double v, String code) {
    final t = v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    return t.replaceAll('.', localeFor(code).decimalSeparator);
  }

  void _template(BuildContext context) {
    final app = AppScope.of(context);
    final cd = app.data.classData(classId)!;
    final csv = templateCsv(
      studentsOf(roster),
      context.t(WebKeys.colStudent),
      context.t(WebKeys.examScoreColumn),
    );
    app.files.save(
      'sinav-${_fileSafe(cd.name)}.csv',
      utf8.encode(csv),
      'text/csv;charset=utf-8',
    );
  }

  Future<void> _import(BuildContext context) async {
    final app = AppScope.of(context);
    final picked = await app.files.pick(
      '.csv,.tsv,.txt,.xlsx,text/csv,'
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    if (picked == null || !context.mounted) return;
    final List<List<String>> rows;
    try {
      rows = readTableFile(picked.bytes);
    } on TableFileError {
      showMessage(context, context.t(WebKeys.examFileUnreadable));
      return;
    }
    if (rows.isEmpty) {
      showMessage(context, context.t(WebKeys.examFileEmpty));
      return;
    }
    final saved = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => ExamImportScreen(
          classId: classId,
          roster: roster,
          fileName: picked.name,
          table: detectColumns(rows),
        ),
      ),
    );
    if (saved != null && context.mounted) {
      showMessage(context, context.t(WebKeys.examImported, {'count': saved}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final code = app.languageCode;
    final cd = app.data.classData(classId)!;
    final exams = ExamView.fromLog(cd.log).exams();
    return CenteredPage(
      children: [
        Text(context.t(WebKeys.examImportHint)),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              key: const Key('exam-import'),
              onPressed: () => _import(context),
              icon: const Icon(Icons.upload_file),
              label: Text(context.t(WebKeys.examImport)),
            ),
            OutlinedButton.icon(
              key: const Key('exam-template'),
              onPressed: () => _template(context),
              icon: const Icon(Icons.download),
              label: Text(context.t(WebKeys.examTemplate)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (exams.isEmpty)
          Text(context.t(I18nKeys.examNone))
        else
          WideTable(
            child: DataTable(
              key: const Key('exams-table'),
              columns: [
                DataColumn(label: Text(context.t(I18nKeys.examTitle))),
                DataColumn(label: Text(context.t(WebKeys.examDate))),
                DataColumn(label: Text(context.t(WebKeys.examResults))),
              ],
              rows: [
                for (final x in exams)
                  DataRow(
                    key: ValueKey('exam-${x.examId}'),
                    cells: [
                      DataCell(
                        Text(
                          x.title == null
                              ? context.t(I18nKeys.examUntitled, {
                                  'date': dayText(x.date),
                                })
                              : isolated(x.title!),
                        ),
                      ),
                      DataCell(Text(dayText(x.date))),
                      DataCell(
                        Text(
                          context.t(I18nKeys.examEntries, {
                            'count': x.resultCount,
                            'max': _number(x.maxScore, code),
                          }),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Önizleme: sütun seçimi, eşleşme, sorunlu satırlar; öğretmen onaylayınca
/// kaydedilir. Kaydedilen not sayısını döndürür.
class ExamImportScreen extends StatefulWidget {
  const ExamImportScreen({
    super.key,
    required this.classId,
    required this.roster,
    required this.fileName,
    required this.table,
  });

  final String classId;
  final Roster roster;
  final String fileName;
  final ImportTable table;

  @override
  State<ExamImportScreen> createState() => _ExamImportScreenState();
}

class _ExamImportScreenState extends State<ExamImportScreen> {
  final _title = TextEditingController();
  final _max = TextEditingController(text: '100');
  late String _day;
  late List<ImportRow> _rows;
  bool _started = false;
  String? _error;

  late final List<RosterMember> _students = studentsOf(widget.roster);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _day = formatDay(AppScope.of(context).access.today());
    final name = widget.fileName;
    final dot = name.lastIndexOf('.');
    _title.text = dot > 0 ? name.substring(0, dot) : name;
    _rematch();
  }

  @override
  void dispose() {
    _title.dispose();
    _max.dispose();
    super.dispose();
  }

  void _rematch() => _rows = matchRows(widget.table, _students);

  double? get _maxScore {
    final m = parseScore(_max.text);
    return m == null || m <= 0 ? null : m;
  }

  Future<void> _pickDay() async {
    final current = parseDay(_day);
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(current.year - 1),
      lastDate: DateTime(current.year + 1, 12, 31),
    );
    if (picked == null) return;
    setState(
      () =>
          _day = formatDay(DateTime.utc(picked.year, picked.month, picked.day)),
    );
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final max = _maxScore;
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = context.t(I18nKeys.examTitleRequired));
      return;
    }
    if (max == null) {
      setState(() => _error = context.t(I18nKeys.examMaxInvalid));
      return;
    }
    if (_rows.any((r) => blocksSave(problemOf(r, _rows, max)))) {
      setState(() => _error = context.t(WebKeys.examFixRows));
      return;
    }
    final items = examEvents(
      rows: _rows,
      examId: newExamId(),
      title: title,
      date: _day,
      maxScore: max,
    );
    if (items.isEmpty) {
      setState(() => _error = context.t(WebKeys.examNothing));
      return;
    }
    try {
      await app.access.recordEvents(
        app.session!.account,
        widget.classId,
        items,
      );
      app.dataChanged();
      if (mounted) Navigator.of(context).pop(items.length);
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = signInMessage(context, e));
    }
  }

  String _problemText(ImportRowProblem p, double? max) => switch (p) {
    ImportRowProblem.none => context.t(WebKeys.examRowOk),
    ImportRowProblem.unmatched => context.t(WebKeys.examRowUnmatched),
    ImportRowProblem.ambiguous => context.t(WebKeys.examRowAmbiguous),
    ImportRowProblem.empty => context.t(WebKeys.examRowEmpty),
    ImportRowProblem.invalidScore => context.t(I18nKeys.examScoreInvalid, {
      'max': max == null ? '?' : _max.text.trim(),
    }),
    ImportRowProblem.duplicate => context.t(WebKeys.examRowDuplicate),
    ImportRowProblem.excluded => context.t(WebKeys.examRowExcluded),
  };

  List<DropdownMenuItem<int>> _columnItems() {
    final h = widget.table.header;
    return [
      for (var c = 0; c < widget.table.width; c++)
        DropdownMenuItem(
          value: c,
          child: Text(
            h != null && c < h.length && h[c].isNotEmpty
                ? isolated(h[c])
                : context.t(WebKeys.examColumnN, {'n': c + 1}),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final max = _maxScore;
    final errorColor = Theme.of(context).colorScheme.error;
    final problems = [
      for (final r in _rows) problemOf(r, _rows, max ?? double.infinity),
    ];
    final ready = problems.where((p) => p == ImportRowProblem.none).length;
    return LumenScaffold(
      title: context.t(WebKeys.examImport),
      body: CenteredPage(
        children: [
          Text(isolated(widget.fileName)),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 260,
                child: TextField(
                  key: const Key('exam-title'),
                  controller: _title,
                  decoration: InputDecoration(
                    labelText: context.t(I18nKeys.examTitle),
                  ),
                ),
              ),
              SizedBox(
                width: 140,
                child: TextField(
                  key: const Key('exam-max'),
                  controller: _max,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: context.t(I18nKeys.examMaxScore),
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('exam-date'),
                onPressed: _pickDay,
                icon: const Icon(Icons.calendar_month),
                label: Text(dayText(_day)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(context.t(WebKeys.examNameColumn)),
              DropdownButton<int>(
                key: const Key('exam-name-col'),
                value: widget.table.nameColumn,
                items: _columnItems(),
                onChanged: (c) => setState(() {
                  widget.table.nameColumn = c!;
                  _rematch();
                }),
              ),
              Text(context.t(WebKeys.examScoreColumn)),
              DropdownButton<int>(
                key: const Key('exam-score-col'),
                value: widget.table.scoreColumn,
                items: _columnItems(),
                onChanged: (c) => setState(() {
                  widget.table.scoreColumn = c!;
                  _rematch();
                }),
              ),
            ],
          ),
          const SizedBox(height: 12),
          WideTable(
            child: DataTable(
              key: const Key('exam-preview'),
              dataRowMinHeight: 56,
              dataRowMaxHeight: double.infinity,
              columns: [
                DataColumn(label: Text(context.t(WebKeys.examLine))),
                DataColumn(label: Text(context.t(WebKeys.examFileName))),
                DataColumn(label: Text(context.t(WebKeys.colStudent))),
                DataColumn(label: Text(context.t(WebKeys.examScoreColumn))),
                DataColumn(label: Text(context.t(WebKeys.examRowStatus))),
                const DataColumn(label: SizedBox.shrink()),
              ],
              rows: [
                for (var i = 0; i < _rows.length; i++)
                  _row(_rows[i], problems[i], max, errorColor),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(context.t(WebKeys.examReady, {'count': ready})),
          if (_error != null)
            Text(
              _error!,
              key: const Key('exam-error'),
              style: TextStyle(color: errorColor),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('exam-save'),
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: Text(context.t(WebKeys.examSave)),
          ),
        ],
      ),
    );
  }

  DataRow _row(ImportRow r, ImportRowProblem p, double? max, Color errorColor) {
    final bad = blocksSave(p);
    final style = bad ? TextStyle(color: errorColor) : null;
    final options = r.candidates.length > 1
        ? [for (final id in r.candidates) widget.roster.member(id)!]
        : _students;
    return DataRow(
      key: ValueKey('exam-row-${r.line}'),
      cells: [
        DataCell(Text('${r.line}')),
        DataCell(
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Text(isolated(r.name), style: style),
          ),
        ),
        DataCell(
          DropdownButton<String?>(
            key: Key('exam-student-${r.line}'),
            value: r.studentId,
            hint: Text(context.t(WebKeys.examChooseStudent)),
            items: [
              for (final m in options)
                DropdownMenuItem(
                  value: m.id,
                  child: Text(isolated(m.displayName)),
                ),
            ],
            onChanged: r.excluded
                ? null
                : (id) => setState(() {
                    r.studentId = id;
                    _error = null;
                  }),
          ),
        ),
        DataCell(Text(isolated(r.scoreText), style: style)),
        // Açıklama alt alta yazılır; tablo ekrana sığar.
        DataCell(
          Container(
            width: 240,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _problemText(p, max),
              key: Key('exam-status-${r.line}'),
              style: style,
            ),
          ),
        ),
        DataCell(
          IconButton(
            key: Key('exam-exclude-${r.line}'),
            tooltip: context.t(
              r.excluded ? WebKeys.examInclude : WebKeys.examExclude,
            ),
            icon: Icon(r.excluded ? Icons.undo : Icons.remove_circle_outline),
            onPressed: () => setState(() {
              r.excluded = !r.excluded;
              _error = null;
            }),
          ),
        ),
      ],
    );
  }
}

/// Dosya adında yalnızca harf, rakam ve tire.
String _fileSafe(String s) {
  final out = s.replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-');
  return out.isEmpty ? 'sinif' : out;
}
