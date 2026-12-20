/// Veliye SMS (Adım 10, §6, ADR-040, ADR-019): taslak hazırlama, onay,
/// iptal, yeniden deneme ve SMS velisinin numarası.
///
/// Kuyruk ve numaralar hub'dadır; ekran yalnızca hub'a bağlıyken çalışır.
/// Metin risk şablonundan gelir ve öğretmen değiştiremez. Onaylanmayan hiçbir
/// mesaj gönderilmez; onay penceresi mesajın tam metnini gösterir.
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../auth/sign_in.dart';
import '../../i18n/i18n.dart';
import '../../sms/sms_access.dart';
import '../common.dart';

class SmsScreen extends StatefulWidget {
  const SmsScreen({super.key, required this.classId});

  final String classId;

  @override
  State<SmsScreen> createState() => _SmsScreenState();
}

class _SmsScreenState extends State<SmsScreen> {
  bool _loading = true;
  SignInError? _error;
  Map<String, String> _phones = const {};
  List<SmsView> _messages = const [];
  List<SmsSkip> _skipped = const [];
  bool _busy = false;

  String get classId => widget.classId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    setState(() => _loading = true);
    try {
      final phones = await app.guardianPhones(classId);
      final messages = await app.smsQueue(classId);
      if (!mounted) return;
      setState(() {
        _phones = phones;
        _messages = messages;
        _error = null;
        _loading = false;
      });
    } on SignInError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// Hub isteği; hata kullanıcıya yazılır. Başarıda listeler yenilenir.
  Future<void> _run(Future<void> Function(AppController app) f) async {
    final app = AppScope.of(context);
    setState(() => _busy = true);
    try {
      await f(app);
      await _load();
    } on SignInError catch (e) {
      if (mounted) showMessage(context, signInMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final app = AppScope.of(context);
    final students = app.students(classId);
    final risky = {
      for (final s in app.classRisk(classId))
        if (s.overall != Light.green) s.studentId,
    };
    final picked = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => _PickStudentsScreen(
          students: students,
          preselected: risky,
          lights: {for (final s in app.classRisk(classId)) s.studentId: s},
        ),
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    await _run((app) async {
      final r = await app.createSms(classId, picked);
      if (!mounted) return;
      setState(() => _skipped = r.skipped);
      showMessage(
        context,
        context.t(I18nKeys.smsCreated, {'count': r.created.length}),
      );
    });
  }

  Future<void> _approve(SmsView m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.t(I18nKeys.smsApproveTitle)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (m.maskedPhone != null)
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(m.maskedPhone!),
                ),
              const SizedBox(height: 8),
              Text(
                m.draft.text,
                key: const Key('approve-text'),
                style: Theme.of(c).textTheme.bodyLarge,
              ),
              const SizedBox(height: 8),
              _LengthInfo(m.length),
              const SizedBox(height: 12),
              Text(
                c.t(SmsAiKeys.approvalNote),
                style: Theme.of(c).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(c.t(I18nKeys.commonCancel)),
          ),
          FilledButton(
            key: const Key('confirm-approve'),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(c.t(SmsAiKeys.approve)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run((app) => app.smsAction(classId, m.draft.id, SmsAction.approve));
  }

  Future<void> _editPhone(RosterMember g) async {
    final ctrl = TextEditingController();
    final phone = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(g.displayName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                key: const Key('phone-input'),
                controller: ctrl,
                keyboardType: TextInputType.phone,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: c.t(SmsAiKeys.phoneLabel),
                  hintText: '0532 123 45 67',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              c.t(I18nKeys.smsPhoneHint),
              style: Theme.of(c).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: Text(c.t(I18nKeys.commonCancel)),
          ),
          FilledButton(
            key: const Key('phone-save'),
            onPressed: () => Navigator.of(c).pop(ctrl.text),
            child: Text(c.t(I18nKeys.commonSave)),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (phone == null || phone.trim().isEmpty || !mounted) return;
    await _run((app) async {
      final masked = await app.setGuardianPhone(classId, g.id, phone);
      if (mounted) {
        showMessage(
          context,
          context.t(SmsAiKeys.phoneSaved, {'phone': masked}),
        );
      }
    });
  }

  Future<void> _deletePhone(RosterMember g) => _run((app) async {
    await app.deleteGuardianPhone(classId, g.id);
    if (mounted) showMessage(context, context.t(I18nKeys.smsPhoneDeleted));
  });

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final members = app.roster(classId)?.members ?? const <RosterMember>[];
    final names = {for (final m in members) m.id: m.displayName};
    final smsGuardians = [
      for (final m in members)
        if (m.role == MemberRole.guardian && m.contactMode == ContactMode.sms)
          m,
    ]..sort((a, b) => a.displayName.compareTo(b.displayName));
    final text = Theme.of(context).textTheme;
    final online = _error == null && !_loading;

    return LumenScaffold(
      title: '${context.t(I18nKeys.teacherSms)} · ${app.className(classId)}',
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              key: const Key('sms-approval-note'),
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: Text(context.t(SmsAiKeys.approvalNote)),
              ),
            ),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              Card(
                key: const Key('sms-needs-hub'),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.wifi_off),
                      title: Text(context.t(I18nKeys.smsNeedsHub)),
                      subtitle: Text(signInMessage(context, _error!)),
                    ),
                    TextButton.icon(
                      key: const Key('sms-reload'),
                      icon: const Icon(Icons.refresh),
                      label: Text(context.t(I18nKeys.smsReload)),
                      onPressed: _load,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const Key('sms-create'),
              icon: const Icon(Icons.edit_note),
              label: Text(context.t(SmsAiKeys.createForStudents)),
              onPressed: online && !_busy ? _create : null,
            ),
            if (_skipped.isNotEmpty)
              Card(
                key: const Key('sms-skipped'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.t(I18nKeys.smsSkippedTitle),
                        style: text.titleSmall,
                      ),
                      for (final s in _skipped)
                        Text(
                          '${names[s.studentId] ?? s.studentId}: '
                          '${context.t(s.messageKey)}',
                          key: Key('skip-${s.studentId}'),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text(context.t(SmsAiKeys.queueTitle), style: text.titleLarge),
            if (online && _messages.isEmpty)
              Text(context.t(SmsAiKeys.queueEmpty)),
            for (final m in _messages)
              _MessageCard(
                view: m,
                studentName: names[m.draft.studentId] ?? m.draft.studentId,
                guardianName: names[m.draft.guardianId] ?? m.draft.guardianId,
                busy: _busy,
                onApprove: () => _approve(m),
                onCancel: () => _run(
                  (app) => app.smsAction(classId, m.draft.id, SmsAction.cancel),
                ),
                onRetry: () => _run(
                  (app) => app.smsAction(classId, m.draft.id, SmsAction.retry),
                ),
              ),
            const SizedBox(height: 16),
            Text(context.t(I18nKeys.smsPhones), style: text.titleLarge),
            if (smsGuardians.isEmpty)
              Text(context.t(SmsAiKeys.skipNoSmsGuardian)),
            for (final g in smsGuardians)
              Card(
                key: Key('phone-${g.id}'),
                child: ListTile(
                  leading: const Icon(Icons.phone_android),
                  title: Text(g.displayName),
                  subtitle: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      _phones[g.id] ?? context.t(I18nKeys.smsPhoneNone),
                      key: Key('phone-mask-${g.id}'),
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: Key('phone-edit-${g.id}'),
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: context.t(I18nKeys.smsPhoneEdit),
                        onPressed: online && !_busy
                            ? () => _editPhone(g)
                            : null,
                      ),
                      if (_phones.containsKey(g.id))
                        IconButton(
                          key: Key('phone-delete-${g.id}'),
                          icon: const Icon(Icons.delete_outline),
                          tooltip: context.t(I18nKeys.smsPhoneDelete),
                          onPressed: online && !_busy
                              ? () => _deletePhone(g)
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LengthInfo extends StatelessWidget {
  const _LengthInfo(this.length);

  final SmsLength length;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    final lang = AppScope.of(context).languageCode;
    // Sayılar dile uygun biçimle (ör. Arapçada 2 için ikil, ADR-045).
    String counted(String base, int n) =>
        translate(countKey(base, n, lang), lang, params: {'n': n});
    final params = {
      'units': counted(I18nKeys.smsCountChars, length.units),
      'segments': counted(I18nKeys.smsCountParts, length.segments),
    };
    if (!length.needsWarning) {
      return Text(context.t(I18nKeys.smsLength, params), style: style);
    }
    return Row(
      key: const Key('sms-length-warning'),
      children: [
        Icon(
          Icons.warning_amber,
          size: 18,
          color: Theme.of(context).colorScheme.error,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            context.t(I18nKeys.smsLengthWarning, params),
            style: style?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.view,
    required this.studentName,
    required this.guardianName,
    required this.busy,
    required this.onApprove,
    required this.onCancel,
    required this.onRetry,
  });

  final SmsView view;
  final String studentName;
  final String guardianName;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final d = view.draft;
    final text = Theme.of(context).textTheme;
    final reason = d.failureReason;
    final reasonText = reason == null
        ? null
        : d.status == SmsStatus.failed
        ? context.t(SmsAiKeys.failedReason, {'reason': reason})
        : context.t('sms.cancelled.$reason');
    final icon = switch (d.status) {
      SmsStatus.awaitingApproval => Icons.hourglass_empty,
      SmsStatus.pending => Icons.schedule_send,
      SmsStatus.sent => Icons.mark_chat_read_outlined,
      SmsStatus.failed => Icons.error_outline,
      SmsStatus.cancelled => Icons.block,
    };
    return Card(
      key: Key('sms-${d.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.t(I18nKeys.smsTo, {
                      'student': studentName,
                      'guardian': guardianName,
                    }),
                    style: text.titleSmall,
                  ),
                ),
                Chip(
                  key: Key('status-${d.id}'),
                  label: Text(context.t(smsStatusKey(d.status.name))),
                ),
              ],
            ),
            if (view.maskedPhone != null)
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(view.maskedPhone!, style: text.bodySmall),
              ),
            const SizedBox(height: 6),
            Text(d.text, style: text.bodyLarge),
            const SizedBox(height: 6),
            _LengthInfo(view.length),
            if (reasonText != null) ...[
              const SizedBox(height: 6),
              Text(
                reasonText,
                style: text.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
            if (d.status == SmsStatus.awaitingApproval ||
                d.status == SmsStatus.failed)
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  if (d.status == SmsStatus.awaitingApproval) ...[
                    TextButton(
                      key: Key('cancel-${d.id}'),
                      onPressed: busy ? null : onCancel,
                      child: Text(context.t(SmsAiKeys.cancel)),
                    ),
                    FilledButton.icon(
                      key: Key('approve-${d.id}'),
                      icon: const Icon(Icons.send),
                      label: Text(context.t(SmsAiKeys.approve)),
                      onPressed: busy ? null : onApprove,
                    ),
                  ],
                  if (d.status == SmsStatus.failed)
                    FilledButton.tonalIcon(
                      key: Key('retry-${d.id}'),
                      icon: const Icon(Icons.refresh),
                      label: Text(context.t(SmsAiKeys.retry)),
                      onPressed: busy ? null : onRetry,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Öğrenci seçimi; sarı ve kırmızı ışıklılar seçili gelir.
class _PickStudentsScreen extends StatefulWidget {
  const _PickStudentsScreen({
    required this.students,
    required this.preselected,
    required this.lights,
  });

  final List<RosterMember> students;
  final Set<String> preselected;
  final Map<String, StudentRiskStatus> lights;

  @override
  State<_PickStudentsScreen> createState() => _PickStudentsScreenState();
}

class _PickStudentsScreenState extends State<_PickStudentsScreen> {
  late final Set<String> _picked = {...widget.preselected};

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(I18nKeys.smsPickTitle),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(context.t(I18nKeys.smsPickHint)),
        ),
        Expanded(
          child: ListView(
            children: [
              for (final s in widget.students)
                CheckboxListTile(
                  key: Key('sms-pick-${s.id}'),
                  value: _picked.contains(s.id),
                  title: Text(s.displayName),
                  secondary: switch (widget.lights[s.id]) {
                    final st? => Text(
                      lightWord(st.overall, AppScope.of(context).languageCode),
                      style: TextStyle(
                        color: LumenLightColors.text(st.overall),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    null => null,
                  },
                  onChanged: (v) => setState(
                    () => v == true ? _picked.add(s.id) : _picked.remove(s.id),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('sms-create-confirm'),
              onPressed: _picked.isEmpty
                  ? null
                  : () => Navigator.of(context).pop([
                      for (final s in widget.students)
                        if (_picked.contains(s.id)) s.id,
                    ]),
              child: Text(context.t(I18nKeys.smsPrepare)),
            ),
          ),
        ),
      ],
    ),
  );
}
