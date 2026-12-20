/// SMS sekmesi: sınıfın SMS kuyruğu (Ş-1 hub uçları, ADR-040).
///
/// Metni hub Katman 1 risk şablonundan üretir; öğretmen değiştiremez. Her taslak
/// tek tek, metni görülerek onaylanır. Onaylanmayan hiçbir mesaj gönderilmez.
/// Rızası olmayan velinin öğrencisi kuyruğa hiç girmez (hub `no_consent`).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/web_access.dart';
import '../class_overview.dart';
import '../i18n.dart';
import '../sms/sms_queue.dart';
import 'common.dart';

class SmsTab extends StatefulWidget {
  const SmsTab({super.key, required this.roster, required this.classId});

  final Roster roster;
  final String classId;

  @override
  State<SmsTab> createState() => _SmsTabState();
}

class _SmsTabState extends State<SmsTab> {
  List<SmsMessage>? _messages;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_refresh());
  }

  SmsQueue get _queue => SmsQueue(AppScope.of(context).access);

  Future<void> _refresh() async {
    final app = AppScope.of(context);
    try {
      final list = await _queue.list(app.session!.account, widget.classId);
      if (!mounted) return;
      setState(() {
        _messages = list;
        _error = null;
      });
    } on SignInError catch (e) {
      if (!mounted) return;
      setState(() => _error = signInMessage(context, e));
    } on SmsRejected catch (e) {
      if (!mounted) return;
      setState(() => _error = _rejectedText(context, e));
    }
  }

  String _name(String studentId) {
    final m = widget.roster.member(studentId);
    return isolated(m?.displayName ?? studentId);
  }

  Future<void> _createDrafts() async {
    final app = AppScope.of(context);
    final rows = classRiskRows(
      widget.roster,
      app.data.classData(widget.classId)!.log,
      asOf: app.access.today(),
    );
    final picked = await showDialog<List<String>>(
      context: context,
      builder: (_) => _PickStudents(rows: rows),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    try {
      final r = await withBusy(
        context,
        () => _queue.createDrafts(app.session!.account, widget.classId, picked),
      );
      if (!mounted) return;
      await _refresh();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            context.t(WebKeys.smsDraftsCreated, {'count': r.created.length}),
          ),
          content: SizedBox(
            width: 480,
            child: ListView(
              shrinkWrap: true,
              children: [
                if (r.skipped.isNotEmpty)
                  Text(
                    context.t(WebKeys.smsSkippedTitle),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                for (final s in r.skipped)
                  ListTile(
                    key: Key('sms-skip-${s.studentId}'),
                    dense: true,
                    leading: const Icon(Icons.block),
                    title: Text(_name(s.studentId)),
                    subtitle: Text(context.t(smsSkipKey(s.reason))),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('sms-result-close'),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(MaterialLocalizations.of(context).closeButtonLabel),
            ),
          ],
        ),
      );
    } on SignInError catch (e) {
      if (mounted) showMessage(context, signInMessage(context, e));
    } on SmsRejected catch (e) {
      if (mounted) showMessage(context, _rejectedText(context, e));
    }
  }

  Future<void> _act(SmsMessage m, SmsAction action) async {
    final app = AppScope.of(context);
    if (action == SmsAction.approve) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.t(WebKeys.smsApproveTitle)),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Numara metnin sonundadır (üç dilde); ayrı, soldan sağa çizilir.
                Wrap(
                  spacing: 4,
                  children: [
                    Text(
                      context.t(WebKeys.smsTo, {
                        'student': _name(m.studentId),
                        'phone': '',
                      }).trimRight(),
                    ),
                    PhoneText(m.phone),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: _SmsText(m, key: const Key('sms-approve-text')),
                ),
                if (m.needsWarning) ...[
                  const SizedBox(height: 8),
                  _SegmentWarning(m.segments),
                ],
                const SizedBox(height: 12),
                Text(context.t(SmsAiKeys.approvalNote)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              key: const Key('sms-approve-confirm'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(context.t(SmsAiKeys.approve)),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    try {
      await _queue.act(app.session!.account, widget.classId, m.id, action);
    } on SignInError catch (e) {
      if (mounted) showMessage(context, signInMessage(context, e));
    } on SmsRejected catch (e) {
      if (mounted) showMessage(context, _rejectedText(context, e));
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final messages = _messages;
    return CenteredPage(
      children: [
        Text(
          context.t(SmsAiKeys.queueTitle),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(context.t(SmsAiKeys.approvalNote)),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              key: const Key('sms-create'),
              onPressed: app.hubReachable == false ? null : _createDrafts,
              icon: const Icon(Icons.sms),
              label: Text(context.t(SmsAiKeys.createForStudents)),
            ),
            OutlinedButton.icon(
              key: const Key('sms-refresh'),
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: Text(context.t(WebKeys.refresh)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_error != null)
          Text(
            _error!,
            key: const Key('sms-error'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          )
        else if (messages == null)
          const CircularProgressIndicator()
        else if (messages.isEmpty)
          Text(context.t(SmsAiKeys.queueEmpty))
        else
          for (final m in messages)
            SizedBox(
              width: 720,
              child: Card(
                key: Key('sms-${m.id}'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _name(m.studentId),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          PhoneText(m.phone),
                          Chip(
                            key: Key('sms-status-${m.id}'),
                            label: Text(context.t(smsStatusKey(m.status))),
                          ),
                          Text(dayText(formatDay(m.createdAt.toLocal()))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _SmsText(m),
                      if (m.needsWarning) _SegmentWarning(m.segments),
                      if (m.failureReason != null)
                        Text(
                          _failureText(context, m),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      if (m.canApprove || m.canCancel || m.canRetry)
                        Wrap(
                          spacing: 8,
                          children: [
                            if (m.canApprove)
                              FilledButton(
                                key: Key('sms-approve-${m.id}'),
                                onPressed: () => _act(m, SmsAction.approve),
                                child: Text(context.t(SmsAiKeys.approve)),
                              ),
                            if (m.canCancel)
                              OutlinedButton(
                                key: Key('sms-cancel-${m.id}'),
                                onPressed: () => _act(m, SmsAction.cancel),
                                child: Text(context.t(SmsAiKeys.cancel)),
                              ),
                            if (m.canRetry)
                              OutlinedButton(
                                key: Key('sms-retry-${m.id}'),
                                onPressed: () => _act(m, SmsAction.retry),
                                child: Text(context.t(SmsAiKeys.retry)),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

String _failureText(BuildContext context, SmsMessage m) {
  final r = m.failureReason!;
  if (m.status == 'cancelled') return context.t('sms.cancelled.$r');
  return context.t(SmsAiKeys.failedReason, {'reason': r});
}

String _rejectedText(BuildContext context, SmsRejected e) => switch (e.code) {
  'no_consent' => context.t(SmsAiKeys.skipNoConsent),
  _ => context.t(WebKeys.smsRejected, {'code': e.code}),
};

/// Mesaj metni velinin dilinin yönüyle (Arapça sağdan sola) gösterilir.
class _SmsText extends StatelessWidget {
  const _SmsText(this.m, {super.key});
  final SmsMessage m;

  @override
  Widget build(BuildContext context) {
    final rtl = localeFor(m.localeCode).isRtl;
    return SizedBox(
      width: double.infinity,
      child: Text(
        m.text,
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        textAlign: TextAlign.start,
      ),
    );
  }
}

class _SegmentWarning extends StatelessWidget {
  const _SegmentWarning(this.segments);
  final int segments;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.warning_amber, size: 18),
      const SizedBox(width: 4),
      Flexible(
        child: Text(context.t(WebKeys.smsSegments, {'count': segments})),
      ),
    ],
  );
}

/// Öğrenci seçimi; kırmızı ve sarı ışıklılar başta seçili gelir.
class _PickStudents extends StatefulWidget {
  const _PickStudents({required this.rows});
  final List<StudentRow> rows;

  @override
  State<_PickStudents> createState() => _PickStudentsState();
}

class _PickStudentsState extends State<_PickStudents> {
  late final Set<String> _selected = {
    for (final r in widget.rows)
      if (r.status.overall != Light.green) r.member.id,
  };

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t(WebKeys.smsPickTitle)),
    content: SizedBox(
      width: 480,
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final r in widget.rows)
            CheckboxListTile(
              key: Key('sms-pick-${r.member.id}'),
              value: _selected.contains(r.member.id),
              onChanged: (v) => setState(
                () => v == true
                    ? _selected.add(r.member.id)
                    : _selected.remove(r.member.id),
              ),
              title: Text(isolated(r.member.displayName)),
              secondary: RiskCell(light: r.status.overall),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
      ),
      FilledButton(
        key: const Key('sms-pick-confirm'),
        onPressed: _selected.isEmpty
            ? null
            : () => Navigator.of(context).pop(_selected.toList()),
        child: Text(context.t(WebKeys.smsPickConfirm)),
      ),
    ],
  );
}
