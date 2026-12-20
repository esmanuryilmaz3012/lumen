/// Yedek hub kurtarması (#20, ADR-044, ADR-021), gerçek hub ile: hub A
/// bozulur, yedekten hub B yeni bir portta açılır. Telefon B'yi yerel ağda
/// bulur, son roster'ı ve bütün günlüğünü geri verir; reddedilen kayıt
/// silinmez. Dönem kaydedilir ve kurtarma bir daha yapılmaz.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/app_controller.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/hub/hub_discovery.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';
import 'package:lumen_mobile/src/i18n/i18n.dart';
import 'package:lumen_mobile/src/ui/home_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

class _RealHttp extends HttpOverrides {}

Future<void> _copyDir(Directory from, Directory to) async {
  await to.create(recursive: true);
  await for (final e in from.list(recursive: true)) {
    final rel = e.path.substring(from.path.length + 1);
    if (e is Directory) {
      await Directory('${to.path}/$rel').create(recursive: true);
    } else if (e is File) {
      await File('${to.path}/$rel').parent.create(recursive: true);
      await e.copy('${to.path}/$rel');
    }
  }
}

void main() {
  Future<T> online<T>(Future<T> Function() f) =>
      HttpOverrides.runWithHttpOverrides(f, _RealHttp());

  (String, Map<String, Object?>) absent(String sid, String day) => (
    EventTypes.attendance,
    {'studentId': sid, 'date': day, 'status': 'absent'},
  );

  group('gerçek hub', () {
    late Directory tmp;
    late HubFixture a;
    HubFixture? b;
    late String classId;
    late DeviceFixture dev;
    late ActiveSession teacher;
    late Event ghost;
    late Event waiting;
    // İkinci öğretmen: hesabı yedekte var, 3-A'ya yedekten sonra atandı.
    late DeviceFixture dev2;
    late String mehmetId;
    late Event lateTeacherEvent;

    setUp(() async {
      await online(() async {
        tmp = await Directory.systemTemp.createTemp('lumen-yedek-');
        final live = Directory('${tmp.path}/usb');
        a = await HubFixture.start(backupDir: live);
        classId = await a.classWithTeacher();
        await a.addMember(classId, {
          'id': 's-1',
          'role': 'student',
          'displayName': 'Ali',
        });
        Future<List<DiscoveredHub>> discover() async => [
          if (b case final hub?)
            DiscoveredHub(
              hubId: hub.runtime.info.hubId,
              schoolName: 'Deneme Okulu',
              fingerprintPrefix: '',
              port: hub.servers.https.port,
              addresses: const ['127.0.0.1'],
            ),
        ];
        dev = await DeviceFixture.create(discovery: discover);
        dev.store.savePairing(await pairWithHub(a.code));
        final mehmet = await a.runtime.service.createTeacher(
          username: 'mehmet',
          displayName: 'Mehmet Öğretmen',
          password: 'ogretmen-sifre',
          pin: '5678',
        );
        mehmetId = mehmet.id;
        await a.runtime.service.createClass('4-B', [mehmet.id]);
        dev2 = await DeviceFixture.create(discovery: discover);
        dev2.store.savePairing(await pairWithHub(a.code));
        await dev2.access.teacherLogin('mehmet', 'ogretmen-sifre', '5678');
        teacher = await dev.access.teacherLogin(
          'ayse',
          'ogretmen-sifre',
          '1234',
        );
        await dev.access.recordEvents(teacher.account, classId, [
          absent('s-1', '2026-12-01'),
        ]);
        await dev.access.sync();

        // Yedek alınır ve o hâliyle dondurulur.
        await a.runtime.backup!.flush();
        await _copyDir(live, Directory('${tmp.path}/yedek'));

        // Yedekten sonra: yeni öğrenci (roster +1) ve yeni olaylar.
        await a.addMember(classId, {
          'id': 's-2',
          'role': 'student',
          'displayName': 'Zeynep',
        });
        await dev.access.sync();
        await dev.access.recordEvents(teacher.account, classId, [
          absent('s-2', '2026-12-02'),
          (
            EventTypes.examResult,
            {
              'studentId': 's-1',
              'examId': 'mat-1',
              'date': '2026-12-03',
              'score': 64,
            },
          ),
        ]);
        await dev.access.sync();
        // Gönderilmemiş bir olay.
        waiting = (await dev.access.recordEvents(teacher.account, classId, [
          absent('s-1', '2026-12-04'),
        ])).single;
        // Eski bir sürümden kalmış, kurala uymayan ve gönderilmiş sayılan
        // bir kayıt: hub B onu kabul etmeyecek.
        ghost = EventWriter(deviceId: dev.store.deviceId, now: () => 1).create(
          EventTypes.attendance,
          {'studentId': 'hayalet', 'date': '2026-12-05', 'status': 'absent'},
        );
        dev.store
          ..addLocalEvents(classId, [ghost])
          ..markSent(classId, [ghost.id]);

        // Yedekten sonra Mehmet 3-A'ya atanır ve bir kayıt yazar.
        await a.runtime.service.addTeacherToClass(classId, mehmetId);
        await dev2.access.sync();
        final m = dev2.store.accounts().single;
        lateTeacherEvent = (await dev2.access.recordEvents(m, classId, [
          absent('s-2', '2026-12-06'),
        ])).single;
        await dev2.access.sync();

        // Hub A bozuldu; yedekten hub B başka bir portta açılır.
        await a.servers.close();
        b = await HubFixture.restoreFrom(Directory('${tmp.path}/yedek'));
      });
    });

    tearDown(() async {
      await dev.dispose();
      await dev2.dispose();
      await b?.dispose();
      b = null;
      await a.dispose();
      await tmp.delete(recursive: true);
    });

    test('telefon yedek hub\'ı bulur, her şeyi geri verir; reddedilen '
        'kayıt silinmez', () async {
      final hubB = b!;
      final epoch = hubB.runtime.service.activeRecovery!.epoch;
      final deviceIds = {
        for (final e in dev.store.eventLog(classId).events) e.id,
      };
      final before = hubB.runtime.service.classLog(classId).length;

      final r = await online(dev.access.sync);
      expect(r.relocated, isTrue);
      expect(r.recovered, isTrue);
      expect(r.recoveryMissingClasses, isEmpty);
      expect(r.recoveryRejected.map((x) => x.eventId), [ghost.id]);
      expect(r.recoveryRejected.single.reason, contains('roster'));
      // Yedekten sonraki iki olay, gönderilmemiş olay ve hub'ın yedekten
      // sonra yazdığı roster değişikliği kaydı geri geldi.
      expect(r.recoveryAdded, 4);

      final onHub = {
        for (final e in hubB.runtime.service.classLog(classId).events) e.id,
      };
      expect(onHub, containsAll(deviceIds.difference({ghost.id})));
      expect(onHub, contains(waiting.id));
      expect(onHub.length, greaterThan(before));
      expect(dev.store.pendingEvents(classId), isEmpty);
      // Reddedilen kayıt yerelde duruyor.
      expect(dev.store.eventLog(classId)[ghost.id], isNotNull);

      // Roster benimsendi: yedekten sonra eklenen öğrenci hub B'de var.
      final rosterB = hubB.runtime.service.roster(classId).roster;
      expect(rosterB.member('s-2'), isNotNull);
      expect(dev.store.pairing!.restoreEpoch, epoch);

      // Sonraki roster değişikliği telefonun doğrulayıcısından geçer.
      await hubB.addMember(classId, {
        'id': 's-3',
        'role': 'student',
        'displayName': 'Can',
      });
      final again = await online(dev.access.sync);
      expect(again.recovered, isFalse, reason: 'dönem zaten kaydedildi');
      expect(again.recoveryRejected, isEmpty);
      expect(dev.store.roster(classId)!.roster.member('s-3'), isNotNull);
      expect(dev.store.eventLog(classId)[ghost.id], isNotNull);
    });

    test('öğretmenin oturumu bitmişse dönem kaydedilmez', () async {
      teacher.account
        ..token = null
        ..tokenExpiresAt = null;
      dev.store.saveAccount(teacher.account);
      // Oturum yokken hub hiç sorulmaz; adres değişmiş olsa da hata yok.
      final r = await online(dev.access.sync);
      expect(r.recovered, isFalse);
      expect(r.needsReauth, [teacher.account.id]);
      expect(dev.store.pairing!.restoreEpoch, isNull);
    });

    test('öğretmen sınıfa yedekten sonra atandıysa (403) sınıfın verisi '
        'telefonda kalır; admin atayınca kurtarma tamamlanır', () async {
      final hubB = b!;
      final epoch = hubB.runtime.service.activeRecovery!.epoch;

      final r = await online(dev2.access.sync);
      expect(r.recovered, isTrue);
      expect(r.recoveryMissingClasses, [classId]);
      expect(dev2.store.pairing!.restoreEpoch, isNull, reason: 'yeniden dene');
      final m = dev2.store.accounts().single;
      expect(m.classIds, contains(classId), reason: 'sınıf düşürülmedi');
      expect(dev2.store.eventLog(classId)[lateTeacherEvent.id], isNotNull);

      await hubB.runtime.service.addTeacherToClass(classId, mehmetId);
      final again = await online(dev2.access.sync);
      expect(again.recovered, isTrue);
      expect(again.recoveryMissingClasses, isEmpty);
      expect(
        hubB.runtime.service.classLog(classId)[lateTeacherEvent.id],
        isNotNull,
      );
      expect(dev2.store.pairing!.restoreEpoch, epoch);
    });
  });

  testWidgets('kurtarma raporu reddedilen kaydı ve eksik sınıfı gösterir', (
    tester,
  ) async {
    final dev = await tester.runAsync(DeviceFixture.create);
    addTearDown(() => tester.runAsync(dev!.dispose));
    final app = AppController(store: dev!.store, access: dev.access);
    final report = SyncReport()
      ..recovered = true
      ..recoveryMissingClasses.add('sinif-9')
      ..recoveryRejected.add(
        const RecoveryRejection('3-A', 'olay-1', 'öğrenci roster\'da yok'),
      );
    await tester.pumpWidget(
      AppScope(
        controller: app,
        child: MaterialApp(
          home: Scaffold(body: RecoveryReportDialog(report: report)),
        ),
      ),
    );
    expect(find.byKey(const Key('recovery-report')), findsOneWidget);
    expect(find.textContaining('sinif-9'), findsOneWidget);
    expect(find.textContaining('roster\'da yok'), findsOneWidget);
    expect(find.textContaining('silinmedi'), findsOneWidget);
  });
}
