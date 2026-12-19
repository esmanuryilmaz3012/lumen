import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_hub/src/auth/auth_service.dart';
import 'package:lumen_hub/src/crypto/keystore.dart';
import 'package:lumen_hub/src/store/hub_state.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late HubStateStore store;
  late AuthService auth;
  late DateTime now;
  final key = SecretKey(List<int>.generate(32, (i) => 255 - i));

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('lumen-auth-');
    store = await HubStateStore.create(
      File('${dir.path}/state.enc'),
      key,
      HubState(hubId: 'h1', schoolName: 'Okul'),
    );
    now = DateTime.utc(2026, 12, 19, 9);
    auth = AuthService(
      store,
      key,
      clock: () => now,
      kdfParams: KdfParams.testing,
    );
    await auth.createAccount(
      username: 'ayse',
      displayName: 'Ayşe Öğretmen',
      role: AccountRole.teacher,
      password: 'gizli-sifre',
      pin: '1234',
    );
  });

  tearDown(() => dir.delete(recursive: true));

  test('doğru şifre + PIN ile giriş, 30 günlük belirteç', () async {
    final r = await auth.login('Ayse', 'gizli-sifre', '1234');
    expect(r, isA<LoginSuccess>());
    final s = r as LoginSuccess;
    expect(s.expiresAt, now.add(const Duration(days: 30)));
    expect((await auth.authenticate(s.token))?.username, 'ayse');
  });

  test('belirteç 30 gün sonra geçersiz olur', () async {
    final s = await auth.login('ayse', 'gizli-sifre', '1234') as LoginSuccess;
    now = now.add(const Duration(days: 30));
    expect(await auth.authenticate(s.token), isNull);
  });

  test('5 yanlış denemeden sonra doğru PIN de 5 dk reddedilir', () async {
    for (var i = 0; i < 4; i++) {
      expect(
          await auth.login('ayse', 'gizli-sifre', '0000'), isA<LoginInvalid>());
    }
    expect(await auth.login('ayse', 'gizli-sifre', '0000'), isA<LoginLocked>());
    expect(await auth.login('ayse', 'gizli-sifre', '1234'), isA<LoginLocked>());

    now = now.add(const Duration(minutes: 5));
    expect(
        await auth.login('ayse', 'gizli-sifre', '1234'), isA<LoginSuccess>());
  });

  test('kilit hub yeniden başlasa da sürer', () async {
    for (var i = 0; i < 5; i++) {
      await auth.login('ayse', 'yanlis-sifre', '1234');
    }
    final reloaded = AuthService(
      await HubStateStore.load(File('${dir.path}/state.enc'), key),
      key,
      clock: () => now,
      kdfParams: KdfParams.testing,
    );
    expect(await reloaded.login('ayse', 'gizli-sifre', '1234'),
        isA<LoginLocked>());
  });

  test('bilinmeyen kullanıcı ve çıkış', () async {
    expect(await auth.login('yok', 'x', '1234'), isA<LoginInvalid>());
    final s = await auth.login('ayse', 'gizli-sifre', '1234') as LoginSuccess;
    await auth.logout(s.token);
    expect(await auth.authenticate(s.token), isNull);
  });

  test('diskte şifre, PIN veya belirteç düz yazılmaz', () async {
    final s = await auth.login('ayse', 'gizli-sifre', '1234') as LoginSuccess;
    final raw = File('${dir.path}/state.enc').readAsBytesSync();
    final text = String.fromCharCodes(raw);
    expect(text, isNot(contains('gizli-sifre')));
    expect(text, isNot(contains(s.token)));
    expect(text, isNot(contains('ayse')), reason: 'durum dosyası şifreli');
  });

  test('hesap kuralları', () async {
    Future<void> create({
      String username = 'mehmet',
      String password = '12345678',
      String pin = '1234',
    }) =>
        auth.createAccount(
          username: username,
          displayName: 'M',
          role: AccountRole.teacher,
          password: password,
          pin: pin,
        );
    expect(
        () => create(username: 'ayse'), throwsA(isA<AccountValidationError>()));
    expect(
        () => create(username: 'a b'), throwsA(isA<AccountValidationError>()));
    expect(
        () => create(password: 'kisa'), throwsA(isA<AccountValidationError>()));
    expect(() => create(pin: '12'), throwsA(isA<AccountValidationError>()));
    expect(() => create(pin: '12ab'), throwsA(isA<AccountValidationError>()));
  });

  test('girdi kuralları anında denetlenebilir (CLI yeniden sorar)', () {
    expect(usernameProblem('Esmanur Yılmaz'), contains('esmanur.yilmaz'));
    expect(usernameProblem('Esmanur'), isNull, reason: 'küçük harfe çevrilir');
    expect(usernameProblem('esmanur.yilmaz'), isNull);
    expect(displayNameProblem('Esmanur Yılmaz'), isNull);
    expect(displayNameProblem('  '), isNotNull);
    expect(passwordProblem('1234567'), isNotNull);
    expect(pinProblem('12345'), isNull);
    expect(pinProblem('1234567'), isNotNull);
  });
}
