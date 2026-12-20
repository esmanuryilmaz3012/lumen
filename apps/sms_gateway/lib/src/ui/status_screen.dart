import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';

import '../gateway_engine.dart';
import '../storage/gateway_store.dart';
import 'app.dart';
import 'scope.dart';

String _time(DateTime t) {
  final l = t.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(l.day)}.${two(l.month)} ${two(l.hour)}:${two(l.minute)}';
}

class StatusScreen extends StatelessWidget {
  const StatusScreen({super.key});

  Future<void> _confirmUnpair(BuildContext context) async {
    final c = GatewayScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(context.t(SmsAiKeys.gatewayUnpairConfirm)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.t(SmsAiKeys.gatewayConfirmNo)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.t(SmsAiKeys.gatewayConfirmYes)),
          ),
        ],
      ),
    );
    if (ok ?? false) await c.unpair();
  }

  @override
  Widget build(BuildContext context) {
    final c = GatewayScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (icon, color, text) = switch (c.lastState) {
      CycleState.ok || null => (
        Icons.cloud_done_outlined,
        scheme.primary,
        context.t(SmsAiKeys.gatewayStatusConnected, {
          'school': c.config!.schoolName,
        }),
      ),
      CycleState.offline => (
        Icons.cloud_off_outlined,
        scheme.error,
        context.t(SmsAiKeys.gatewayStatusOffline),
      ),
      CycleState.unauthorized => (
        Icons.link_off,
        scheme.error,
        context.t(SmsAiKeys.gatewayStatusUnpaired),
      ),
      CycleState.noPermission => (
        Icons.block,
        scheme.error,
        context.t(SmsAiKeys.gatewayPermissionNeeded),
      ),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(SmsAiKeys.gatewayTitle)),
        actions: [
          const LanguageButton(),
          IconButton(
            tooltip: context.t(SmsAiKeys.gatewayUnpair),
            icon: const Icon(Icons.link_off),
            onPressed: () => _confirmUnpair(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: c.runCycle,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!c.hasPermission)
              Card(
                color: scheme.errorContainer,
                child: ListTile(
                  leading: const Icon(Icons.sms_failed_outlined),
                  title: Text(context.t(SmsAiKeys.gatewayPermissionNeeded)),
                  trailing: FilledButton(
                    onPressed: c.requestPermission,
                    child: Text(context.t(SmsAiKeys.gatewayPermissionGrant)),
                  ),
                ),
              ),
            Card(
              child: ListTile(
                leading: Icon(icon, color: color, size: 36),
                title: Text(text, key: const Key('connectionStatus')),
                subtitle: c.lastCheck == null
                    ? null
                    : Text(
                        context.t(SmsAiKeys.gatewayStatusLastCheck, {
                          'time': _time(c.lastCheck!),
                        }),
                      ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        context.t(SmsAiKeys.gatewayStatusSent, {
                          'count': c.sentCount,
                        }),
                        key: const Key('sentCount'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        context.t(SmsAiKeys.gatewayStatusFailed, {
                          'count': c.failedCount,
                        }),
                        key: const Key('failedCount'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                context.t(SmsAiKeys.gatewayStatusKeepOpen),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Text(
              context.t(SmsAiKeys.gatewayStatusRecent),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (c.recent.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(context.t(SmsAiKeys.gatewayStatusNone)),
              ),
            for (final r in c.recent) _RecordTile(r),
          ],
        ),
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile(this.r);

  final SendRecord r;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      leading: Icon(
        r.sent ? Icons.check_circle_outline : Icons.error_outline,
        color: r.sent ? scheme.primary : scheme.error,
      ),
      // Numara her zaman soldan sağa yazılır (Arapça arayüzde de).
      title: Text(r.maskedPhone ?? '—', textDirection: TextDirection.ltr),
      subtitle: Text(
        r.sent
            ? context.t(smsStatusKey(SmsStatus.sent.name))
            : context.t(smsFailureKey(r.reason), {'reason': r.reason ?? '?'}),
      ),
      trailing: Text(_time(r.at)),
    );
  }
}
