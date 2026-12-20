/// Öğretmenin SMS kuyruğu ve veli numarası (Adım 10, ADR-040, ADR-019),
/// gerçek hub ile: numara yalnızca maskeli döner, rızasız veli atlanır,
/// taslak onaylanınca `pending` olur, iptal edilebilir. Hub'a ulaşılamazken
/// ekran düğmeleri kapalıdır.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/app_controller.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';
import 'package:lumen_mobile/src/i18n/i18n.dart';
import 'package:lumen_mobile/src/sms/sms_access.dart';
import 'package:lumen_mobile/src/ui/teacher/sms_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

class _RealHttp extends HttpOverrides {}

void main() {
  late HubFixture hub;
  late String classId;
  late DeviceFixture dev;
  late ActiveSession teacher;
  late AppController app;

  setUp(() async {
    await HttpOverrides.runWithHttpOverrides(() async {
      hub = await HubFixture.start();
      classId = await hub.classWithTeacher();
      for (final (id, name) in [
        ('s-a', 'Ali'),
        ('s-b', 'Banu'),
        ('s-c', 'Cem'),
      ]) {
        await hub.addMember(classId, {
          'id': id,
          'role': 'student',
          'displayName': name,
        });
      }
      for (final (gid, sid) in [('v-a', 's-a'), ('v-c', 's-c')]) {
        await hub.addMember(classId, {
          'id': gid,
          'role': 'guardian',
          'displayName': '$sid velisi',
          'contactMode': 'sms',
          'linkedStudentIds': [sid],
        });
      }
      dev = await DeviceFixture.create();
      dev.store.savePairing(await pairWithHub(hub.code));
      teacher = await dev.access.teacherLogin('ayse', 'ogretmen-sifre', '1234');
    }, _RealHttp());
    app = AppController(store: dev.store, access: dev.access)..open(teacher);
  });

  tearDown(() async {
    await dev.dispose();
    await hub.dispose();
  });

  Future<T> online<T>(Future<T> Function() f) =>
      HttpOverrides.runWithHttpOverrides(f, _RealHttp());

  test('numara yalnızca maskeli döner; geçersiz numara gönderilmez', () async {
    await online(() async {
      final masked = await app.setGuardianPhone(
        classId,
        'v-a',
        '0532 123 45 67',
      );
      expect(masked, isNot(contains('123')));
      expect(masked, endsWith('67'));
      expect(await app.guardianPhones(classId), {'v-a': masked});

      await expectLater(
        app.setGuardianPhone(classId, 'v-a', '12'),
        throwsA(
          isA<SignInError>()
              .having(
                (e) => e.problem,
                'problem',
                SignInProblem.requestRejected,
              )
              .having((e) => e.hubCode, 'kod', 'invalid_phone'),
        ),
      );
      await app.deleteGuardianPhone(classId, 'v-a');
      expect(await app.guardianPhones(classId), isEmpty);
    });
    // Numara cihaza yazılmaz.
    expect(
      dev.store.roster(classId)!.roster.toJson().toString(),
      isNot(contains('532')),
    );
  });

  test('taslak → onay → pending; rızasız ve SMS velisiz öğrenci atlanır; '
      'iptal', () async {
    await online(() async {
      await app.setGuardianPhone(classId, 'v-a', '0532 123 45 67');
      await app.setGuardianPhone(classId, 'v-c', '0533 765 43 21');
      // Yalnızca Ali'nin velisinin rızası var.
      await app.record(classId, [
        (
          EventTypes.consent,
          {'studentId': 's-a', 'guardianId': 'v-a', 'granted': true},
        ),
      ]);
      await app.sync();

      final r = await app.createSms(classId, ['s-a', 's-b', 's-c']);
      expect(r.created.map((m) => m.draft.studentId), ['s-a']);
      expect(
        {for (final s in r.skipped) s.studentId: s.reason},
        {'s-b': 'no_sms_guardian', 's-c': 'no_consent'},
      );
      final draft = r.created.single;
      expect(draft.draft.status, SmsStatus.awaitingApproval);
      expect(draft.maskedPhone, endsWith('67'));
      expect(draft.length.segments, greaterThanOrEqualTo(1));
      expect(
        translate(const SmsSkip('s-c', 'v-c', 'no_consent').messageKey, 'tr'),
        contains('rıza'),
      );

      // Aynı veliye ikinci taslak: zaten bekliyor.
      final again = await app.createSms(classId, ['s-a']);
      expect(again.skipped.single.reason, 'already_queued');

      final approved = await app.smsAction(
        classId,
        draft.draft.id,
        SmsAction.approve,
      );
      expect(approved.draft.status, SmsStatus.pending);
      expect(approved.draft.approvedBy, teacher.account.id);

      // Onaylanmış mesaj iptal edilemez (yalnızca onay bekleyen).
      await expectLater(
        app.smsAction(classId, draft.draft.id, SmsAction.cancel),
        throwsA(isA<SignInError>()),
      );

      final second = await app.createSms(classId, ['s-a']);
      final cancelled = await app.smsAction(
        classId,
        second.created.single.draft.id,
        SmsAction.cancel,
      );
      expect(cancelled.draft.status, SmsStatus.cancelled);

      final queue = await app.smsQueue(classId);
      expect(
        {for (final m in queue) m.draft.id: m.draft.status},
        {
          draft.draft.id: SmsStatus.pending,
          second.created.single.draft.id: SmsStatus.cancelled,
        },
      );
    });
  });

  test('hub oturumu bitmişse istek gönderilmez', () async {
    teacher.account
      ..token = null
      ..tokenExpiresAt = null;
    await expectLater(
      app.smsQueue(classId),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'problem',
          SignInProblem.tokenExpired,
        ),
      ),
    );
  });

  testWidgets('hub\'a ulaşılamazken: neden yazılır, düğmeler kapalı', (
    tester,
  ) async {
    // Widget testinde ağ yoktur: istekler hub'a ulaşmaz.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        controller: app,
        child: MaterialApp(home: SmsScreen(classId: classId)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sms-approval-note')), findsOneWidget);
    expect(find.byKey(const Key('sms-needs-hub')), findsOneWidget);
    expect(
      tester
          .widget<ButtonStyleButton>(find.byKey(const Key('sms-create')))
          .enabled,
      isFalse,
    );
    // SMS velileri listelenir; numara düğmesi kapalı.
    expect(find.byKey(const Key('phone-v-a')), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(find.byKey(const Key('phone-edit-v-a')))
          .onPressed,
      isNull,
    );
  });
}
