/// Hub olmadan aktarım: cihaz sertifikası, sürüm özeti, paket, QR kareleri,
/// `.lumen` dosyası (ADR-016).
library;

import 'dart:convert';
import 'dart:math';

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  late RosterSigner hub;
  final now = DateTime.utc(2026, 12, 19, 10);

  Future<SignedRoster> roster(
    String classId, {
    int version = 1,
    List<String> teachers = const ['t-ayse', 't-mehmet'],
    RosterSigner? signer,
  }) =>
      (signer ?? hub).sign(
        Roster(
          classId: classId,
          version: version,
          issuedAt: now.toIso8601String(),
          members: [
            for (final t in teachers)
              RosterMember(id: t, role: MemberRole.teacher, displayName: t),
            const RosterMember(
              id: 'ogr-1',
              role: MemberRole.student,
              displayName: 'Ali',
            ),
            const RosterMember(
              id: 'ogr-2',
              role: MemberRole.student,
              displayName: 'Zeynep',
            ),
          ],
        ),
      );

  Future<({DeviceSigner key, SignedDeviceCertificate cert})> device(
    String deviceId,
    String accountId, {
    List<String> classIds = const ['3-A'],
    DateTime? expiresAt,
    RosterSigner? signer,
  }) async {
    final key = await DeviceSigner.generate();
    final cert = await signDeviceCertificate(
      signer ?? hub,
      DeviceCertificate(
        deviceId: deviceId,
        accountId: accountId,
        displayName: 'Ayşe Öğretmen',
        classIds: classIds,
        publicKey: key.publicKeyBase64,
        issuedAt: now,
        expiresAt: expiresAt ?? now.add(const Duration(days: 30)),
      ),
    );
    return (key: key, cert: cert);
  }

  Event attendance(String dev, int ms, String sid, String status) => Event(
        id: '$dev-$ms',
        deviceId: dev,
        hlc: Hlc(ms, 0, dev),
        type: EventTypes.attendance,
        data: {'studentId': sid, 'date': '2026-12-18', 'status': status},
      );

  setUp(() async => hub = await RosterSigner.generate());

  Future<TransferImport> open(
    List<int> bytes, {
    Map<String, SignedRoster>? local,
    EventLog? log,
    DateTime? at,
  }) async =>
      openTransfer(
        bytes,
        hubKey: hub.publicKey,
        now: at ?? now,
        localRosters: local ?? {'3-A': await roster('3-A')},
        localLog: (_) => log ?? EventLog(),
      );

  Matcher problem(TransferProblem p) => throwsA(
        isA<TransferError>().having((e) => e.problem, 'problem', p),
      );

  group('sürüm özeti', () {
    test('her cihazın en büyük HLC\'si; sonrası seçilir', () {
      final log = [
        attendance('a', 1, 'ogr-1', 'present'),
        attendance('a', 5, 'ogr-2', 'present'),
        attendance('b', 3, 'ogr-1', 'absent'),
      ];
      final v = versionVectorOf(log);
      expect(v['a'], const Hlc(5, 0, 'a'));
      expect(v['b'], const Hlc(3, 0, 'b'));
      final later = [
        ...log,
        attendance('a', 9, 'ogr-1', 'absent'),
        attendance('c', 1, 'ogr-2', 'absent')
      ];
      expect(eventsAfter(later, v).map((e) => e.id), ['a-9', 'c-1']);
      expect(eventsAfter(later, {}), hasLength(5), reason: 'boş özet: hepsi');
      expect(versionVectorFromJson(versionVectorToJson(v)), v);
    });

    test('birleşince iki tarafın özeti eşit olur', () {
      final a = [attendance('a', 1, 'ogr-1', 'present')];
      final b = [attendance('b', 2, 'ogr-1', 'absent')];
      final aGets = [...a, ...eventsAfter(b, versionVectorOf(a))];
      final bGets = [...b, ...eventsAfter(a, versionVectorOf(b))];
      expect(versionVectorOf(aGets), versionVectorOf(bGets));
    });
  });

  group('aktarım paketi', () {
    test(
        '§16: iki cihaz farklı yoklama girer; birleşince son HLC kazanır, '
        'hiçbir kayıt kaybolmaz', () async {
      final a = await device('dev-a', 't-ayse');
      final aLog = EventLog([attendance('dev-a', 1000, 'ogr-1', 'present')]);
      final bLog = EventLog([attendance('dev-b', 2000, 'ogr-1', 'absent')]);

      final bytes = await buildTransfer(
        signer: a.key,
        certificate: a.cert,
        classes: [
          ClassBundle(
            classId: '3-A',
            roster: await roster('3-A'),
            events: eventsAfter(aLog.events, versionVectorOf(bLog.events)),
          ),
        ],
        now: now,
      );
      final imp = await open(bytes, log: bLog);
      expect(imp.sender.displayName, 'Ayşe Öğretmen');
      expect(imp.newEvents, 1);

      bLog.addAll(imp.classes.single.events);
      expect(bLog.length, 2, reason: 'iki kayıt da günlükte');
      final status = AttendanceView.fromLog(bLog); // son HLC kazanır
      expect(status.statusOf('ogr-1', '2026-12-18'), AttendanceStatus.absent);
    });

    test('düz metin pakette görünmez; aynı olay ikinci kez yinelenen sayılır',
        () async {
      final a = await device('dev-a', 't-ayse');
      final e = attendance('dev-a', 1, 'ogr-1', 'present');
      final bytes = await buildTransfer(
        signer: a.key,
        certificate: a.cert,
        classes: [
          ClassBundle(classId: '3-A', roster: await roster('3-A'), events: [e]),
        ],
        now: now,
      );
      expect(utf8.decode(bytes), isNot(contains('ogr-1')));
      final imp = await open(bytes, log: EventLog([e]));
      expect(imp.newEvents, 0);
      expect(imp.classes.single.duplicates, 1);
    });

    test('hub olayları gitmez; kurala uymayan olay tek başına reddedilir',
        () async {
      final a = await device('dev-a', 't-ayse');
      final bytes = await buildTransfer(
        signer: a.key,
        certificate: a.cert,
        classes: [
          ClassBundle(
            classId: '3-A',
            roster: await roster('3-A'),
            events: [
              attendance('dev-a', 1, 'ogr-1', 'present'),
              attendance('dev-a', 2, 'ogr-yok', 'present'),
              Event(
                id: 'rc',
                deviceId: 'hub',
                hlc: const Hlc(3, 0, 'hub'),
                type: EventTypes.rosterChange,
                data: const {'rosterVersion': 2},
              ),
            ],
          ),
        ],
        now: now,
      );
      final c = (await open(bytes)).classes.single;
      expect(c.events.map((e) => e.id), ['dev-a-1']);
      expect(c.rejected.single.eventId, 'dev-a-2');
    });

    test('aynı id farklı içerik sessizce ezilmez', () async {
      final a = await device('dev-a', 't-ayse');
      final mine = attendance('dev-a', 1, 'ogr-1', 'present');
      final forged = attendance('dev-a', 1, 'ogr-1', 'absent');
      final bytes = await buildTransfer(
        signer: a.key,
        certificate: a.cert,
        classes: [
          ClassBundle(
            classId: '3-A',
            roster: await roster('3-A'),
            events: [forged],
          ),
        ],
        now: now,
      );
      final c = (await open(bytes, log: EventLog([mine]))).classes.single;
      expect(c.events, isEmpty);
      expect(c.rejected.single.reason, contains('farklı içerik'));
    });

    test('daha yeni roster uygulanır; eski roster yereldekini geri almaz',
        () async {
      final a = await device('dev-a', 't-ayse');
      Future<List<int>> withRoster(int v) async => buildTransfer(
            signer: a.key,
            certificate: a.cert,
            classes: [
              ClassBundle(
                classId: '3-A',
                roster: await roster('3-A', version: v),
                events: const [],
              ),
            ],
            now: now,
          );
      final local = {'3-A': await roster('3-A', version: 2)};
      final newer =
          (await open(await withRoster(3), local: local)).classes.single;
      expect(newer.rosterUpdated, isTrue);
      expect(newer.roster.version, 3);
      final older =
          (await open(await withRoster(1), local: local)).classes.single;
      expect(older.rosterUpdated, isFalse);
      expect(older.roster.version, 2);
    });

    test('sahte sertifika (başka hub) reddedilir', () async {
      final other = await RosterSigner.generate();
      final a = await device('dev-a', 't-ayse', signer: other);
      final bytes = await buildTransfer(
        signer: a.key,
        certificate: a.cert,
        classes: [
          ClassBundle(
              classId: '3-A', roster: await roster('3-A'), events: const []),
        ],
        now: now,
      );
      await expectLater(open(bytes), problem(TransferProblem.untrustedSender));
    });

    test('süresi geçmiş sertifika reddedilir', () async {
      final a = await device(
        'dev-a',
        't-ayse',
        expiresAt: now.add(const Duration(days: 1)),
      );
      final bytes = await buildTransfer(
        signer: a.key,
        certificate: a.cert,
        classes: [
          ClassBundle(
              classId: '3-A', roster: await roster('3-A'), events: const []),
        ],
        now: now,
      );
      await expectLater(
        open(bytes, at: now.add(const Duration(days: 2))),
        problem(TransferProblem.expired),
      );
    });

    test('başkasının anahtarıyla imzalanmış paket reddedilir', () async {
      final a = await device('dev-a', 't-ayse');
      final thief = await DeviceSigner.generate();
      final bytes = await buildTransfer(
        signer: thief,
        certificate: a.cert,
        classes: [
          ClassBundle(
              classId: '3-A', roster: await roster('3-A'), events: const []),
        ],
        now: now,
      );
      await expectLater(open(bytes), problem(TransferProblem.badSignature));
    });

    test('roster\'dan çıkarılmış öğretmen reddedilir', () async {
      final a = await device('dev-a', 't-ayse');
      final bytes = await buildTransfer(
        signer: a.key,
        certificate: a.cert,
        classes: [
          ClassBundle(
              classId: '3-A', roster: await roster('3-A'), events: const []),
        ],
        now: now,
      );
      final local = {
        '3-A': await roster('3-A', version: 2, teachers: ['t-mehmet']),
      };
      await expectLater(
        open(bytes, local: local),
        problem(TransferProblem.senderNotTeacher),
      );
    });

    test('başka sınıfın öğretmeni ve ortak olmayan sınıf', () async {
      final a = await device('dev-a', 't-ayse', classIds: ['4-B']);
      final bytes = await buildTransfer(
        signer: a.key,
        certificate: a.cert,
        classes: [
          ClassBundle(
              classId: '4-B', roster: await roster('4-B'), events: const []),
        ],
        now: now,
      );
      await expectLater(open(bytes), problem(TransferProblem.noCommonClass));

      final b = await device('dev-b', 't-ayse', classIds: ['4-B']);
      final into3A = await buildTransfer(
        signer: b.key,
        certificate: b.cert,
        classes: [
          ClassBundle(
              classId: '3-A', roster: await roster('3-A'), events: const []),
        ],
        now: now,
      );
      await expectLater(
          open(into3A), problem(TransferProblem.senderNotTeacher));
    });
  });

  group('QR kareleri', () {
    final data = List<int>.generate(2500, (i) => (i * 31) % 256);

    test('karışık sıra ve tekrarlarla yeniden kurulur', () {
      final frames = encodeQrFrames(data, random: Random(1));
      expect(frames, hasLength(7));
      final asm = QrFrameAssembler();
      final order = [...frames.reversed, ...frames]..shuffle(Random(2));
      for (final f in order) {
        asm.add(f);
      }
      expect(asm.isComplete, isTrue);
      expect(asm.bytes, data);
    });

    test('kayıp kare bilinir; bozuk CRC ve başka paket yok sayılır', () {
      final frames = encodeQrFrames(data, random: Random(1));
      final other = encodeQrFrames(data, random: Random(9));
      final asm = QrFrameAssembler()..add(frames[0]);
      expect(asm.add(other[1]), isFalse, reason: 'başka paket');
      final parts = frames[1].split(':');
      parts[3] = '00000000';
      expect(asm.add(parts.join(':')), isFalse);
      expect(asm.add('rastgele bir QR'), isFalse);
      expect(asm.rejected, 2);
      for (final f in frames.skip(2)) {
        asm.add(f);
      }
      expect(asm.isComplete, isFalse);
      expect(asm.missing, [2]);
      expect(asm.progress, closeTo(6 / 7, 1e-9));
      expect(() => asm.bytes, throwsStateError);
      asm.add(frames[1]);
      expect(asm.bytes, data);
    });

    test('alıcı anahtar QR\'ı gidiş-dönüş; büyük özet atılır', () {
      final code = ReceiverKeyCode(
        publicKey: base64.encode(List.filled(32, 7)),
        vectors: {
          '3-A': {'dev-a': const Hlc(5, 1, 'dev-a')},
        },
      );
      final back = ReceiverKeyCode.parse(code.encode());
      expect(back.publicKey, code.publicKey);
      expect(back.vectors['3-A']!['dev-a'], const Hlc(5, 1, 'dev-a'));
      expect(
          ReceiverKeyCode.parse(code.encode(maxLength: 50)).vectors, isEmpty);
      expect(ReceiverKeyCode.looksLike('LMN1:abc'), isFalse);
    });

    test('uçtan uca: alıcı anahtarına şifreli paket karelerle taşınır',
        () async {
      final a = await device('dev-a', 't-ayse');
      final receiver = await SyncKeyPair.generate();
      final key = ReceiverKeyCode.parse(
        ReceiverKeyCode(publicKey: receiver.publicKeyBase64, vectors: const {})
            .encode(),
      );
      final transfer = await buildTransfer(
        signer: a.key,
        certificate: a.cert,
        classes: [
          ClassBundle(
            classId: '3-A',
            roster: await roster('3-A'),
            events: [attendance('dev-a', 1, 'ogr-1', 'present')],
          ),
        ],
        now: now,
      );
      final sealed =
          await sealRequest(syncPublicKeyFrom(key.publicKey), transfer);
      final frames =
          encodeQrFrames(utf8.encode(jsonEncode(sealed.box.toJson())));

      final asm = QrFrameAssembler();
      frames.forEach(asm.add);
      final box = SealedBox.fromJson(
        jsonDecode(utf8.decode(asm.bytes)) as Map<String, Object?>,
      );
      final opened = await receiver.openRequest(box);
      expect((await open(opened.plaintext)).newEvents, 1);
    });
  });

  group('.lumen dosyası', () {
    test('parola kuralı', () {
      expect(lumenPasswordProblem('kisa'), LumenPasswordProblem.tooShort);
      expect(
          lumenPasswordProblem('aaaaaaaaaaaa'), LumenPasswordProblem.tooSimple);
      expect(
          lumenPasswordProblem('1234567890'), LumenPasswordProblem.tooSimple);
      expect(
          lumenPasswordProblem('0987654321'), LumenPasswordProblem.tooSimple);
      expect(
          lumenPasswordProblem('QWERTYUIOP'), LumenPasswordProblem.tooSimple);
      expect(
          lumenPasswordProblem('ababababab'), LumenPasswordProblem.tooSimple);
      expect(lumenPasswordProblem('mavi-kalem-42'), isNull);
    });

    test('gidiş-dönüş; yanlış parola ve bozuk dosya reddedilir', () async {
      final payload = utf8.encode('gizli yoklama');
      final file = await encodeLumenFile(
        payload,
        'mavi-kalem-42',
        params: PasswordKdfParams.testing,
      );
      expect(isLumenFile(file), isTrue);
      expect(utf8.decode(file), isNot(contains('gizli')));
      expect(await decodeLumenFile(file, 'mavi-kalem-42'), payload);
      await expectLater(
        decodeLumenFile(file, 'yesil-kalem-42'),
        throwsA(isA<SealError>()),
      );
      final broken = [...file]..[file.length - 20] ^= 1;
      await expectLater(
        decodeLumenFile(broken, 'mavi-kalem-42'),
        throwsA(isA<SealError>()),
      );
      await expectLater(
        decodeLumenFile(utf8.encode('{}'), 'mavi-kalem-42'),
        throwsA(isA<SealError>()),
      );
    });

    test('aşırı bellek isteyen dosya açılmaz', () async {
      final file = await encodeLumenFile(
        [1, 2, 3],
        'mavi-kalem-42',
        params: PasswordKdfParams.testing,
      );
      final text = utf8.decode(file);
      final json = jsonDecode(text.substring(lumenFileMagic.length))
          as Map<String, Object?>;
      (json['header']! as Map<String, Object?>)['m'] = 1 << 30;
      final evil = utf8.encode(lumenFileMagic + jsonEncode(json));
      await expectLater(
        decodeLumenFile(evil, 'mavi-kalem-42'),
        throwsA(isA<SealError>()),
      );
    });
  });
}
