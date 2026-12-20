/// Çift gönderim koruması ve bildirilemeyen sonuçlar (ADR-041).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_sms_gateway/src/gateway_engine.dart';
import 'package:lumen_sms_gateway/src/hub/gateway_client.dart';
import 'package:lumen_sms_gateway/src/sms/sms_sender.dart';
import 'package:lumen_sms_gateway/src/storage/gateway_store.dart';

import 'gateway_e2e_test.dart' show FakeSender;

class FakeApi implements GatewayApi {
  List<OutgoingSms> queue = [];
  final reports = <(String, bool, String?)>[];
  int failReports = 0;

  @override
  Future<List<OutgoingSms>> fetchQueue() async => List.of(queue);

  @override
  Future<void> reportStatus(
    String smsId, {
    required bool sent,
    String? reason,
  }) async {
    if (failReports > 0) {
      failReports--;
      throw const _Offline();
    }
    reports.add((smsId, sent, reason));
  }
}

class _Offline implements Exception {
  const _Offline();
}

void main() {
  const m = OutgoingSms(id: 'sms-1', phone: '+905321234567', text: 'metin');

  test(
    'bildirim ulaşmazsa mesaj yeniden gönderilmez, yalnızca bildirilir',
    () async {
      final api = FakeApi()
        ..queue = [m]
        ..failReports = 1;
      final sender = FakeSender();
      final store = MemoryGatewayStore();
      final engine = GatewayEngine(client: api, sender: sender, store: store);

      // 1. tur: gönderildi ama bildirim ağ hatasıyla düştü.
      expect((await engine.runOnce()).state, CycleState.offline);
      expect(sender.sent, hasLength(1));
      expect(store.log.single.reported, isFalse);

      // 2. tur: kira doldu, hub aynı mesajı yeniden verdi.
      expect((await engine.runOnce()).state, CycleState.ok);
      expect(sender.sent, hasLength(1), reason: 'iki kez gönderilmemeli');
      expect(api.reports, [('sms-1', true, null)]);
      expect(store.log.single.reported, isTrue);
    },
  );

  test('günlük en fazla $maxLogEntries kayıt tutar', () async {
    final api = FakeApi()
      ..queue = [
        for (var i = 0; i < maxLogEntries + 5; i++)
          OutgoingSms(id: 'sms-$i', phone: '+905321234567', text: 't'),
      ];
    final store = MemoryGatewayStore();
    await GatewayEngine(
      client: api,
      sender: FakeSender(),
      store: store,
    ).runOnce();
    expect(store.log, hasLength(maxLogEntries));
    expect(store.log.last.id, 'sms-${maxLogEntries + 4}');
  });

  test('başarısız gönderimin nedeni bildirilir', () async {
    final api = FakeApi()..queue = [m];
    await GatewayEngine(
      client: api,
      sender: FakeSender(outcome: const SendOutcome.failed('radio_off')),
      store: MemoryGatewayStore(),
    ).runOnce();
    expect(api.reports, [('sms-1', false, 'radio_off')]);
  });
}
