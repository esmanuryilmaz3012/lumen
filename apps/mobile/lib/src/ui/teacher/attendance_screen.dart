/// Yoklama ekranı (Adım 6): gün seç, dokunarak işaretle, "Tümünü geldi",
/// "Geçen haftadan kopyala", kaydet. Çevrimdışı çalışır; düzeltme yeni bir
/// olaydır ve son yazılan kazanır (§2.3).
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/sign_in.dart';
import '../../i18n/i18n.dart';
import '../common.dart';
import 'teacher_common.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key, required this.classId});

  final String classId;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  DateTime? _day;

  /// Kayıtlı durumlar (günlükte).
  Map<String, AttendanceStatus> _saved = const {};

  /// Ekrandaki işaretler; kaydedilince olay olur.
  Map<String, AttendanceStatus> _marks = {};
  bool _saving = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_day == null) _load(AppScope.of(context).today);
  }

  AttendanceView get _view =>
      AttendanceView.fromLog(AppScope.of(context).eventLog(widget.classId));

  void _load(DateTime day) {
    _day = day;
    _saved = _view.dayStatuses(formatDay(day));
    _marks = {..._saved};
    _error = null;
  }

  void _set(String id, AttendanceStatus s) => setState(() => _marks[id] = s);

  void _allPresent(List<RosterMember> students) => setState(() {
    for (final s in students) {
      _marks[s.id] = AttendanceStatus.present;
    }
  });

  /// ADR-018: 7 gün önceki kayıtlar yüklenir; o gün kaydı olmayan öğrencinin
  /// işareti değişmez. Kaydetmeden önce düzeltilebilir.
  void _copyLastWeek(List<RosterMember> students) {
    final last = _view.sameDayLastWeek(formatDay(_day!));
    final ids = {for (final s in students) s.id};
    final usable = {
      for (final e in last.entries)
        if (ids.contains(e.key)) e.key: e.value,
    };
    if (usable.isEmpty) {
      showMessage(context, context.t(I18nKeys.attendanceLastWeekEmpty));
      return;
    }
    setState(() => _marks.addAll(usable));
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final day = formatDay(_day!);
    final changed = [
      for (final e in _marks.entries)
        if (_saved[e.key] != e.value) e,
    ]..sort((a, b) => a.key.compareTo(b.key));
    if (changed.isEmpty) {
      showMessage(context, context.t(I18nKeys.attendanceNothingToSave));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await app.record(widget.classId, [
        for (final e in changed)
          (
            EventTypes.attendance,
            {'studentId': e.key, 'date': day, 'status': e.value.name},
          ),
      ]);
      if (!mounted) return;
      setState(() => _load(_day!));
      showMessage(context, context.t(I18nKeys.commonSaved));
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = signInMessage(context, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final students = app.students(widget.classId);
    final done = students.where((s) => _marks[s.id] != null).length;
    return LumenScaffold(
      title:
          '${context.t(I18nKeys.teacherAttendance)} · '
          '${app.className(widget.classId)}',
      body: Column(
        children: [
          DayTile(
            key: const Key('attendance-date'),
            day: _day!,
            onChanged: (d) => setState(() => _load(d)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('all-present'),
                  icon: const Icon(Icons.done_all),
                  label: Text(context.t(I18nKeys.attendanceAllPresent)),
                  onPressed: () => _allPresent(students),
                ),
                OutlinedButton.icon(
                  key: const Key('copy-last-week'),
                  icon: const Icon(Icons.content_copy),
                  label: Text(context.t(I18nKeys.attendanceCopyLastWeek)),
                  onPressed: () => _copyLastWeek(students),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              context.t(I18nKeys.attendanceMarked, {
                'done': done,
                'total': students.length,
              }),
              key: const Key('marked-count'),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final s in students)
                  _StudentRow(
                    student: s,
                    status: _marks[s.id],
                    onChanged: (v) => _set(s.id, v),
                  ),
              ],
            ),
          ),
          if (_error != null) ErrorText(_error!),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('save-attendance'),
                icon: const Icon(Icons.save_outlined),
                label: Text(context.t(I18nKeys.commonSave)),
                onPressed: _saving ? null : _save,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tek öğrenci: satıra dokunmak geldi/gelmedi arasında geçer; iki düğme
/// büyük dokunma alanıdır.
class _StudentRow extends StatelessWidget {
  const _StudentRow({
    required this.student,
    required this.status,
    required this.onChanged,
  });

  final RosterMember student;
  final AttendanceStatus? status;
  final ValueChanged<AttendanceStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    final id = student.id;
    return ListTile(
      key: Key('att-$id'),
      minTileHeight: 64,
      title: Text(student.displayName),
      subtitle: status == null
          ? Text(context.t(I18nKeys.attendanceUnmarked))
          : null,
      onTap: () => onChanged(
        status == AttendanceStatus.absent
            ? AttendanceStatus.present
            : AttendanceStatus.absent,
      ),
      trailing: SegmentedButton<AttendanceStatus>(
        emptySelectionAllowed: true,
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: AttendanceStatus.present,
            label: Text(
              context.t(I18nKeys.attendancePresent),
              key: Key('att-$id-present'),
            ),
          ),
          ButtonSegment(
            value: AttendanceStatus.absent,
            label: Text(
              context.t(I18nKeys.attendanceAbsent),
              key: Key('att-$id-absent'),
            ),
          ),
        ],
        selected: {?status},
        onSelectionChanged: (s) {
          if (s.isNotEmpty) onChanged(s.first);
        },
      ),
    );
  }
}
