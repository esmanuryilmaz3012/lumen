import 'dart:convert';

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  group('şifreli zarf (X25519 + AES-GCM)', () {
    test('istek ve yanıt gidiş-dönüş', () async {
      final hub = await SyncKeyPair.generate();
      final req = await sealRequestJson(hub.publicKey, {'merhaba': 'hub'});

      // Telden geçiyormuş gibi JSON'a çevrilip geri okunur.
      final wire = SealedBox.fromJson(
        jsonDecode(jsonEncode(req.box.toJson())) as Map<String, Object?>,
      );
      final opened = await hub.openRequest(wire);
      expect(opened.json, {'merhaba': 'hub'});

      final res = await opened.sealResponseJson({'merhaba': 'cihaz'});
      expect(await req.openResponseJson(res), {'merhaba': 'cihaz'});
    });

    test('düz metin zarfta görünmez', () async {
      final hub = await SyncKeyPair.generate();
      final req = await sealRequestJson(hub.publicKey, {'ogrenci': 'Ayşe'});
      expect(jsonEncode(req.box.toJson()), isNot(contains('Ayşe')));
    });

    test('başka bir hub açamaz', () async {
      final hub = await SyncKeyPair.generate();
      final other = await SyncKeyPair.generate();
      final req = await sealRequestJson(hub.publicKey, {'x': 1});
      expect(() => other.openRequest(req.box), throwsA(isA<SealError>()));
    });

    test('başlıkla oynanırsa zarf açılmaz', () async {
      final hub = await SyncKeyPair.generate();
      final req = await sealRequestJson(hub.publicKey, {'x': 1});
      final json = req.box.toJson();
      final header = Map<String, Object?>.from(json['header']! as Map)
        ..['extra'] = 'oynandı';
      final tampered = SealedBox.fromJson({...json, 'header': header});
      expect(() => hub.openRequest(tampered), throwsA(isA<SealError>()));
    });

    test('şifreli metin bozulursa zarf açılmaz', () async {
      final hub = await SyncKeyPair.generate();
      final req = await sealRequestJson(hub.publicKey, {'x': 1});
      final ct = [...req.box.cipherText];
      ct[0] ^= 1;
      final broken = SealedBox(
        header: req.box.header,
        nonce: req.box.nonce,
        cipherText: ct,
        mac: req.box.mac,
      );
      expect(() => hub.openRequest(broken), throwsA(isA<SealError>()));
    });

    test('yanıt yalnızca kendi isteğiyle açılır', () async {
      final hub = await SyncKeyPair.generate();
      final req1 = await sealRequestJson(hub.publicKey, {'n': 1});
      final req2 = await sealRequestJson(hub.publicKey, {'n': 2});
      final res1 = await (await hub.openRequest(req1.box)).sealResponseJson({});
      expect(() => req2.openResponse(res1), throwsA(isA<SealError>()));
    });

    test('istek zarfı yanıt yerine kullanılamaz (yön ayrımı)', () async {
      final hub = await SyncKeyPair.generate();
      final req = await sealRequestJson(hub.publicKey, {'n': 1});
      expect(() => req.openResponse(req.box), throwsA(isA<SealError>()));
    });

    test('aynı tohumdan aynı anahtar (hub yeniden açılışı)', () async {
      final seed = List<int>.generate(32, (i) => i);
      final a = await SyncKeyPair.fromSeed(seed);
      final b = await SyncKeyPair.fromSeed(seed);
      expect(a.publicKeyBase64, b.publicKeyBase64);
      expect(
        syncPublicKeyFrom(a.publicKeyBase64).bytes,
        a.publicKey.bytes,
      );
    });

    test('bilinmeyen zarf sürümü reddedilir', () {
      expect(
        () => SealedBox.fromJson({
          'header': {'v': 99},
          'nonce': '',
          'ct': '',
          'mac': '',
        }),
        throwsA(isA<SealError>()),
      );
    });
  });

  group('istemci olay kuralları (hub ve cihaz ortak)', () {
    final roster = _roster();
    final w = EventWriter(deviceId: 'ogretmen-a', now: () => 1000);
    bool none(String _) => false;

    test('geçerli yoklama kabul edilir', () {
      final e = w.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-12-01',
        'status': 'absent',
      });
      expect(clientEventProblem(roster, e, exists: none), isNull);
    });

    test('roster\'da olmayan öğrenci reddedilir', () {
      final e = w.create(EventTypes.attendance, {
        'studentId': 'yabanci',
        'date': '2026-12-01',
        'status': 'absent',
      });
      expect(clientEventProblem(roster, e, exists: none), contains('roster'));
    });

    test('hub türü (roster değişikliği) istemciden gelemez', () {
      final e = w.create(EventTypes.rosterChange, {'rosterVersion': 9});
      expect(
        clientEventProblem(roster, e, exists: none),
        contains('izin verilmeyen'),
      );
    });

    test('bozuk tarih ve not reddedilir', () {
      final badDay = w.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-13-45',
        'status': 'absent',
      });
      final badScore = w.create(EventTypes.examResult, {
        'studentId': 's1',
        'examId': 'mat-1',
        'date': '2026-12-01',
        'score': 120,
      });
      expect(clientEventProblem(roster, badDay, exists: none), isNotNull);
      expect(clientEventProblem(roster, badScore, exists: none), isNotNull);
    });

    test('silme aynı gönderimdeki olayı hedefleyebilir', () {
      final e = w.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-12-01',
        'status': 'present',
      });
      final del = w.create(EventTypes.delete, {'targetId': e.id});
      expect(
        () => validateClientEvents(roster, [e, del], exists: none),
        returnsNormally,
      );
      expect(
        () => validateClientEvents(roster, [del], exists: none),
        throwsA(
          isA<EventRuleError>()
              .having((x) => x.index, 'index', 0)
              .having((x) => x.reason, 'reason', contains('silinecek')),
        ),
      );
    });
  });

  test(
    '§16: iki cihaz farklı yoklama girer, şifreli eşitlemeyle birleşir; '
    'son HLC kazanır, hiçbir kayıt kaybolmaz',
    () async {
      final roster = _roster();
      // A önce "geldi" der; B daha sonra (daha büyük HLC) "gelmedi" der.
      final a = EventWriter(deviceId: 'ogretmen-a', now: () => 1000);
      final b = EventWriter(deviceId: 'ogretmen-b', now: () => 2000);
      final fromA = a.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-12-01',
        'status': 'present',
      });
      final fromB = b.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-12-01',
        'status': 'absent',
      });
      final logA = EventLog([fromA]);
      final logB = EventLog([fromB]);

      // B, olaylarını A'nın anahtarına şifreli paketle yollar (QR/dosya/LAN
      // yollarının ortak zarfı).
      final keyA = await SyncKeyPair.generate();
      final req = await sealRequestJson(keyA.publicKey, {
        'events': [for (final e in logB.events) e.toJson()],
      });
      final opened = await keyA.openRequest(req.box);
      final incoming = [
        for (final e in opened.json['events']! as List<Object?>)
          Event.fromJson(e! as Map<String, Object?>),
      ];
      validateClientEvents(roster, incoming, exists: logA.contains);

      final mergedAB = logA.merge(EventLog(incoming));
      final mergedBA = logB.merge(logA);

      for (final merged in [mergedAB, mergedBA]) {
        expect(merged.length, 2, reason: 'iki kayıt da günlükte kalır');
        expect(
          AttendanceView.fromLog(merged).statusOf('s1', '2026-12-01'),
          AttendanceStatus.absent,
          reason: 'son HLC (B) kazanır',
        );
      }
      // Birleşim değişmeli ve idempotent.
      expect(mergedAB.ids, mergedBA.ids);
      expect(mergedAB.merge(mergedBA).length, 2);
    },
  );

  test('eşitleme mesajları JSON gidiş-dönüş', () async {
    final signer = await RosterSigner.generate();
    final w = EventWriter(deviceId: 'ogretmen-a', now: () => 1000);
    final e = w.create(EventTypes.attendance, {
      'studentId': 's1',
      'date': '2026-12-01',
      'status': 'absent',
    });
    final req = HubSyncRequest(
      deviceId: 'ogretmen-a',
      classes: [
        ClassPush(classId: '5A', sinceSeq: 3, events: [e]),
      ],
    );
    final req2 = HubSyncRequest.fromJson(
      jsonDecode(jsonEncode(req.toJson())) as Map<String, Object?>,
    );
    expect(req2.classes.single.events.single.canonical, e.canonical);
    expect(req2.classes.single.sinceSeq, 3);

    final res = HubSyncResponse(
      classes: [
        ClassPull(
          classId: '5A',
          roster: await signer.sign(_roster()),
          events: [e],
          lastSeq: 4,
          hasMore: false,
          accepted: [e.id],
          rejected: const [RejectedEvent('x', 'neden')],
        ),
      ],
      dropped: const ['6B'],
    );
    final res2 = HubSyncResponse.fromJson(
      jsonDecode(jsonEncode(res.toJson())) as Map<String, Object?>,
    );
    expect(res2.classes.single.lastSeq, 4);
    expect(res2.classes.single.accepted, [e.id]);
    expect(res2.classes.single.rejected.single.reason, 'neden');
    expect(res2.dropped, ['6B']);
    expect(
      () => HubSyncResponse.fromJson(req.toJson()),
      throwsA(isA<FormatException>()),
    );
  });
}

Roster _roster() => Roster(
      classId: '5A',
      version: 1,
      issuedAt: '2026-12-19T08:00:00Z',
      members: const [
        RosterMember(
          id: 't1',
          role: MemberRole.teacher,
          displayName: 'Öğretmen',
        ),
        RosterMember(id: 's1', role: MemberRole.student, displayName: 'Ahmet'),
      ],
    );
