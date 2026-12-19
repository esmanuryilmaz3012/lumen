/// Uçtan uca, gerçek hub ile: iki öğretmen telefonu hub olmadan `.lumen`
/// dosyası ve QR kareleriyle veri taşır; sonra hub'a iletilir (ADR-016).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';
import 'package:lumen_mobile/src/storage/local_store.dart';
import 'package:lumen_mobile/src/sync/transfer_service.dart';

import 'support.dart';

void main() {
  late HubFixture hub;
  late String classId;
  late DeviceFixture a;
  late DeviceFixture b;
  late ActiveSession sa;
  late ActiveSession sb;

  TransferService transfer(DeviceFixture d) =>
      TransferService(d.store, kdfParams: PasswordKdfParams.testing);

  setUp(() async {
    hub = await HubFixture.start();
    classId = await hub.classWithTeacher();
    await hub.addMember(classId, {
      'id': 'ogr-1',
      'role': 'student',
      'displayName': 'Ali',
    });
    final mehmet = await hub.runtime.service.createTeacher(
      username: 'mehmet',
      displayName: 'Mehmet Kaya',
      password: 'ogretmen-sifre',
      pin: '5678',
    );
    await hub.runtime.service.addTeacherToClass(classId, mehmet.id);

    a = await DeviceFixture.create();
    b = await DeviceFixture.create();
    for (final d in [a, b]) {
      d.store.savePairing(await pairWithHub(hub.code));
    }
    sa = await a.access.teacherLogin('ayse', 'ogretmen-sifre', '1234');
    sb = await b.access.teacherLogin('mehmet', 'ogretmen-sifre', '5678');
  });

  tearDown(() async {
    await a.dispose();
    await b.dispose();
    await hub.dispose();
  });

  String today() => formatDay(DateTime.now());

  Future<void> mark(DeviceFixture d, ActiveSession s, String status) =>
      d.access.recordEvent(s.account, classId, EventTypes.attendance, {
        'studentId': 'ogr-1',
        'date': today(),
        'status': status,
      });

  test('LAN eşitlemesi cihaz sertifikası verir', () async {
    expect(a.store.deviceCertificate(sa.account.id), isNotNull);
    expect(transfer(a).canSend(sa.account), isTrue);
    final cert = a.store.deviceCertificate(sa.account.id)!.certificate;
    expect(cert.deviceId, a.store.deviceId);
    expect(cert.classIds, [classId]);
  });

  test('§16 dosyayla: iki telefon farklı yoklama, hub yok; birleşince '
      'son kayıt kazanır, hiçbiri kaybolmaz; sonra hub\'a gider', () async {
    await hub.servers.close(); // ağ yok
    await mark(a, sa, 'present');
    await mark(b, sb, 'absent');

    final file = await transfer(a).exportFile(sa.account, 'mavi-kalem-42');
    expect(isLumenFile(file), isTrue);

    await expectLater(
      transfer(b).openFile(sb.account, file, 'yanlis-parola-1'),
      throwsA(isA<SealError>()),
    );
    final imp = await transfer(b).openFile(sb.account, file, 'mavi-kalem-42');
    expect(imp.sender.displayName, 'Ayşe Öğretmen');
    expect(imp.newEvents, 1);
    final applied = transfer(b).apply(sb.account, imp, SyncPath.file);
    expect(applied.added, 1);
    expect(b.store.lastSyncPath, SyncPath.file);

    final log = b.store.eventLog(classId);
    expect(log.live(EventTypes.attendance), hasLength(2));
    expect(
      AttendanceView.fromLog(log).statusOf('ogr-1', today()),
      AttendanceStatus.absent,
      reason: 'B sonra yazdı',
    );
    expect(b.store.pendingCount(), 2, reason: 'ikisi de hub\'a gidecek');

    // aynı dosya ikinci kez: yeni bir şey yok
    final again = await transfer(b).openFile(sb.account, file, 'mavi-kalem-42');
    expect(again.newEvents, 0);
  });

  test('QR: alıcı özeti sayesinde yalnızca eksikler gider', () async {
    await mark(a, sa, 'present');
    await a.access.sync(); // A'nın kaydı hub'da
    await b.access.sync(); // B onu hub'dan aldı
    await mark(a, sa, 'absent'); // yalnızca A'da

    final session = await transfer(b).startQrReceive(sb.account);
    final frames = await transfer(a).qrFrames(sa.account, session.code);
    final asm = QrFrameAssembler();
    for (final f in frames.reversed) {
      asm.add(f);
    }
    final imp = await transfer(b).openQr(sb.account, session, asm.bytes);
    expect(imp.newEvents, 1);
    expect(imp.classes.single.duplicates, 0, reason: 'bilinen olay gitmedi');
    transfer(b).apply(sb.account, imp, SyncPath.qr);
    expect(b.store.lastSyncPath, SyncPath.qr);

    // başka bir alıcının anahtarıyla açılamaz
    final other = await transfer(b).startQrReceive(sb.account);
    await expectLater(
      transfer(b).openQr(sb.account, other, asm.bytes),
      throwsA(isA<SealError>()),
    );

    // içe aktarılan olay hub'a iletilir, hub reddetmez
    final report = await b.access.sync();
    expect(report.sent, 1);
    expect(report.rejected, isEmpty);
  });

  test('sertifikası olmayan cihaz gönderemez; alıcı QR\'ı olmayan metin '
      'reddedilir', () async {
    final c = await DeviceFixture.create();
    addTearDown(c.dispose);
    c.store
      ..savePairing(a.store.pairing!)
      ..saveAccount(sa.account)
      ..saveRoster(a.store.roster(classId)!);
    await expectLater(
      transfer(c).exportFile(sa.account, 'mavi-kalem-42'),
      throwsA(
        isA<TransferSetupError>().having(
          (e) => e.problem,
          'problem',
          TransferSetupProblem.needsHubSync,
        ),
      ),
    );
    await expectLater(
      transfer(a).qrFrames(sa.account, 'https://ornek.com'),
      throwsA(
        isA<TransferSetupError>().having(
          (e) => e.problem,
          'problem',
          TransferSetupProblem.notReceiverCode,
        ),
      ),
    );
  });

  test('sınıftan çıkarılan öğretmenin dosyası, yeni roster\'ı bilen cihazda '
      'reddedilir', () async {
    final file = await transfer(a).exportFile(sa.account, 'mavi-kalem-42');
    // Ayşe'yi sınıftan çıkarmak: yeni roster sürümü (öğretmen yalnızca Mehmet)
    final svc = hub.runtime.service;
    final current = svc.roster(classId).roster;
    final signed = await svc.signer.sign(
      Roster(
        classId: classId,
        version: current.version + 1,
        issuedAt: DateTime.now().toUtc().toIso8601String(),
        members: [
          for (final m in current.members)
            if (m.id != sa.account.id) m,
        ],
      ),
    );
    b.store.saveRoster(signed);
    await expectLater(
      transfer(b).openFile(sb.account, file, 'mavi-kalem-42'),
      throwsA(
        isA<TransferError>().having(
          (e) => e.problem,
          'problem',
          TransferProblem.senderNotTeacher,
        ),
      ),
    );
  });
}
