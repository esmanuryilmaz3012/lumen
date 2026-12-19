/// Gateway döngüsü (ADR-041): kuyruğu al → gönder → sonucu bildir.
///
/// Çift gönderim koruması: gönderilen her mesajın id'si ve sonucu, hub'a
/// bildirilmeden **önce** yerel günlüğe yazılır. Hub aynı mesajı yeniden
/// verirse (ör. bildirim ağ yüzünden ulaşmadı ve kira doldu) mesaj tekrar
/// gönderilmez; yalnızca kayıtlı sonuç yeniden bildirilir.
library;

import 'package:lumen_core/lumen_core.dart';

import 'hub/gateway_client.dart';
import 'sms/sms_sender.dart';
import 'storage/gateway_store.dart';

enum CycleState { ok, offline, unauthorized, noPermission }

class CycleResult {
  const CycleResult(this.state, {this.sent = 0, this.failed = 0});

  final CycleState state;
  final int sent;
  final int failed;
}

class GatewayEngine {
  GatewayEngine({
    required this.client,
    required this.sender,
    required this.store,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final GatewayApi client;
  final SmsSender sender;
  final GatewayStore store;
  final DateTime Function() _clock;
  bool _running = false;

  /// Tek tur. Aynı anda iki tur çalışmaz.
  Future<CycleResult> runOnce() async {
    if (_running) return const CycleResult(CycleState.ok);
    _running = true;
    try {
      return await _cycle();
    } finally {
      _running = false;
    }
  }

  Future<CycleResult> _cycle() async {
    if (!await sender.hasPermission()) {
      return const CycleResult(CycleState.noPermission);
    }
    final log = await store.readLog();
    final reportedNow = <String>{};
    try {
      // Önce önceki turlardan bildirilememiş sonuçlar.
      for (var i = 0; i < log.length; i++) {
        if (!log[i].reported) {
          log[i] = await _report(log[i]);
          reportedNow.add(log[i].id);
          await store.writeLog(log);
        }
      }

      final queue = await client.fetchQueue();
      var sent = 0;
      var failed = 0;
      for (final m in queue) {
        final known = log.indexWhere((r) => r.id == m.id);
        if (known >= 0) {
          // Daha önce gönderildi: yeniden gönderme, yalnızca bildir.
          if (reportedNow.add(m.id)) {
            log[known] = await _report(log[known]);
            await store.writeLog(log);
          }
          continue;
        }
        final outcome = await sender.send(m.phone, m.text);
        final record = SendRecord(
          id: m.id,
          sent: outcome.sent,
          reason: outcome.reason,
          at: _clock(),
          maskedPhone: maskPhone(m.phone),
        );
        log.add(record);
        if (log.length > maxLogEntries) {
          log.removeRange(0, log.length - maxLogEntries);
        }
        await store.writeLog(log); // bildirimden önce
        log[log.length - 1] = await _report(record);
        await store.writeLog(log);
        outcome.sent ? sent++ : failed++;
      }
      return CycleResult(CycleState.ok, sent: sent, failed: failed);
    } on GatewayHttpError catch (e) {
      return CycleResult(
        e.unauthorized ? CycleState.unauthorized : CycleState.offline,
      );
    } on Exception {
      return const CycleResult(CycleState.offline);
    }
  }

  /// Sonucu bildirir. 409 (kira başka gateway'de ya da mesaj artık
  /// beklemiyor) veya 404 da "bildirildi" sayılır: hub'ın vereceği başka bir
  /// şey yoktur ve aynı kaydı sonsuza dek denemek anlamsızdır.
  Future<SendRecord> _report(SendRecord r) async {
    try {
      await client.reportStatus(r.id, sent: r.sent, reason: r.reason);
    } on GatewayHttpError catch (e) {
      if (e.status != 409 && e.status != 404) rethrow;
    }
    return r.markReported();
  }
}
