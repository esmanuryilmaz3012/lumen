/// Veli görüşmesi ekle (Adım 6): tarih, öğrenciye bağlı veli, kısa not.
/// Not alanına hassas bilgi yazılmaması hatırlatılır (§10, KVKK).
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/sign_in.dart';
import '../../i18n/i18n.dart';
import '../common.dart';
import 'teacher_common.dart';

class MeetingScreen extends StatefulWidget {
  const MeetingScreen({
    super.key,
    required this.classId,
    required this.studentId,
  });

  final String classId;
  final String studentId;

  @override
  State<MeetingScreen> createState() => _MeetingScreenState();
}

class _MeetingScreenState extends State<MeetingScreen> {
  final _note = TextEditingController();
  DateTime? _day;
  String? _guardianId;
  bool _saving = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _day ??= AppScope.of(context).today;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final note = _note.text.trim();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await app.record(widget.classId, [
        (
          EventTypes.meeting,
          {
            'studentId': widget.studentId,
            'date': formatDay(_day!),
            'guardianId': ?_guardianId,
            if (note.isNotEmpty) 'note': note,
          },
        ),
      ]);
      if (!mounted) return;
      showMessage(context, context.t(I18nKeys.commonSaved));
      Navigator.of(context).pop();
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = signInMessage(context, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final guardians = [
      for (final m
          in app.roster(widget.classId)?.members ?? const <RosterMember>[])
        if (m.role == MemberRole.guardian &&
            m.linkedStudentIds.contains(widget.studentId))
          m,
    ];
    return LumenScaffold(
      title: context.t(I18nKeys.meetingAdd),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DayTile(
            key: const Key('meeting-date'),
            day: _day!,
            onChanged: (d) => setState(() => _day = d),
          ),
          DropdownButtonFormField<String?>(
            key: const Key('meeting-guardian'),
            initialValue: _guardianId,
            decoration: InputDecoration(
              labelText: context.t(I18nKeys.meetingGuardian),
            ),
            items: [
              DropdownMenuItem(
                value: null,
                child: Text(context.t(I18nKeys.meetingNoGuardian)),
              ),
              for (final g in guardians)
                DropdownMenuItem(value: g.id, child: Text(g.displayName)),
            ],
            onChanged: (v) => setState(() => _guardianId = v),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('meeting-note'),
            controller: _note,
            maxLines: 3,
            maxLength: 280,
            decoration: InputDecoration(
              labelText: context.t(I18nKeys.meetingNote),
              helperText: context.t(I18nKeys.meetingNoteHint),
              helperMaxLines: 2,
            ),
          ),
          if (_error != null) ErrorText(_error!),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('save-meeting'),
            icon: const Icon(Icons.save_outlined),
            label: Text(context.t(I18nKeys.commonSave)),
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}
