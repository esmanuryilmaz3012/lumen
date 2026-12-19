import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/auth/local_auth.dart';
import 'package:lumen_mobile/src/storage/local_store.dart';

import 'support.dart';

void main() {
  late DeviceFixture dev;
  late DateTime now;

  setUp(() async {
    now = DateTime.utc(2026, 12, 19, 10);
    dev = await DeviceFixture.create(clock: () => now);
    dev.store.saveAccount(
      LocalAccount(
        id: 'ogr-1',
        role: MemberRole.student,
        displayName: 'Ali',
        classIds: const ['c1'],
        pinHash: await hashPin('2468', params: PinParams.testing),
      ),
    );
  });

  tearDown(() => dev.dispose());

  test('PIN özeti düz PIN içermez ve doğrulanır', () async {
    final h = await hashPin('2468', params: PinParams.testing);
    expect(h, startsWith(r'argon2id$'));
    expect(h, isNot(contains('2468')));
    expect(await verifyPin('2468', h), isTrue);
    expect(await verifyPin('2469', h), isFalse);
  });

  test('PIN kuralı: 4–6 rakam', () {
    expect(isValidPin('1234'), isTrue);
    expect(isValidPin('123456'), isTrue);
    expect(isValidPin('123'), isFalse);
    expect(isValidPin('1234567'), isFalse);
    expect(isValidPin('12a4'), isFalse);
  });

  test('5 yanlış PIN → 5 dk kilit; kilit yeniden açılışta sürer', () async {
    final auth = LocalAuth(dev.store, clock: () => now);
    for (var left = 4; left >= 1; left--) {
      final r = await auth.check('ogr-1', '0000');
      expect((r as PinWrong).attemptsLeft, left);
    }
    expect(await auth.check('ogr-1', '0000'), isA<PinLocked>());

    // Uygulama kapanıp açıldı: yeni nesne, aynı veritabanı.
    final reopened = LocalAuth(dev.store, clock: () => now);
    expect(
      await reopened.check('ogr-1', '2468'),
      isA<PinLocked>(),
      reason: 'doğru PIN de kilitliyken reddedilir',
    );

    now = now.add(const Duration(minutes: 5));
    expect(await reopened.check('ogr-1', '2468'), isA<PinOk>());
    expect(dev.store.account('ogr-1')!.failedAttempts, 0);
  });
}
