/// Hub anahtar deposu (ADR-014).
///
/// Yönetici parolası Argon2id ile bir anahtara dönüştürülür ve bu anahtar
/// depodaki sırları AES-256-GCM ile şifreler. Parola diskte tutulmaz; hub her
/// açılışta parolayı ister. Veriyi (olaylar, hesaplar) parolanın kendisi değil,
/// depodaki ayrı bir veri anahtarı (DEK) şifreler: parola değişince yalnızca
/// bu dosya yeniden şifrelenir.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:meta/meta.dart';

import '../util/fs_retry.dart';

/// Argon2id parametreleri. Dosyaya yazılır; açarken dosyadakiler kullanılır.
@immutable
class KdfParams {
  const KdfParams({
    required this.memoryKib,
    required this.iterations,
    required this.parallelism,
  });

  factory KdfParams.fromJson(Map<String, Object?> json) => KdfParams(
        memoryKib: json['m'] as int,
        iterations: json['t'] as int,
        parallelism: json['p'] as int,
      );

  /// OWASP'ın Argon2id için en düşük önerisi: 19 MiB, 2 tur, 1 iş parçacığı.
  static const production = KdfParams(
    memoryKib: 19456,
    iterations: 2,
    parallelism: 1,
  );

  /// Yalnızca testler için: hızlı ama güvensiz.
  static const testing = KdfParams(memoryKib: 8, iterations: 1, parallelism: 1);

  final int memoryKib;
  final int iterations;
  final int parallelism;

  Argon2id algorithm() => Argon2id(
        memory: memoryKib,
        iterations: iterations,
        parallelism: parallelism,
        hashLength: 32,
      );

  Map<String, Object?> toJson() => {
        'm': memoryKib,
        't': iterations,
        'p': parallelism,
      };
}

Uint8List randomBytes(int n) {
  final rnd = Random.secure();
  return Uint8List.fromList(List<int>.generate(n, (_) => rnd.nextInt(256)));
}

/// Depodaki sırlar; hepsi 32 bayt.
@immutable
class HubSecrets {
  const HubSecrets({
    required this.rosterSeed,
    required this.caKey,
    required this.tlsKey,
    required this.dataKey,
    required this.syncKey,
  });

  /// Adım 4 ve öncesinde yazılmış depolarda `syncKey` yoktur; o durumda
  /// [syncKey] boş döner ve [Keystore.open] anahtarı üretip depoyu yeniler.
  factory HubSecrets.fromJson(Map<String, Object?> json) {
    Uint8List b(String k) => base64.decode(json[k] as String);
    return HubSecrets(
      rosterSeed: b('rosterSeed'),
      caKey: b('caKey'),
      tlsKey: b('tlsKey'),
      dataKey: b('dataKey'),
      syncKey: json['syncKey'] == null ? Uint8List(0) : b('syncKey'),
    );
  }

  /// Yeni bir hub için tüm sırlar.
  factory HubSecrets.generate({
    required Uint8List caKey,
    required Uint8List tlsKey,
  }) =>
      HubSecrets(
        rosterSeed: randomBytes(32),
        caKey: caKey,
        tlsKey: tlsKey,
        dataKey: randomBytes(32),
        syncKey: randomBytes(32),
      );

  /// Ed25519 roster imza anahtarının tohumu.
  final Uint8List rosterSeed;

  /// Yerel CA'nın ECDSA P-256 özel skaleri.
  final Uint8List caKey;

  /// Sunucu (TLS) sertifikasının ECDSA P-256 özel skaleri.
  final Uint8List tlsKey;

  /// Veri şifreleme anahtarı (DEK): olay günlüğü ve hub durumu.
  final Uint8List dataKey;

  /// X25519 eşitleme anahtarının tohumu: cihaz–hub yükleri bu anahtara
  /// şifrelenir (ADR-016).
  final Uint8List syncKey;

  HubSecrets withSyncKey(Uint8List key) => HubSecrets(
        rosterSeed: rosterSeed,
        caKey: caKey,
        tlsKey: tlsKey,
        dataKey: dataKey,
        syncKey: key,
      );

  SecretKey get dataSecretKey => SecretKey(dataKey);

  Map<String, Object?> toJson() => {
        'rosterSeed': base64.encode(rosterSeed),
        'caKey': base64.encode(caKey),
        'tlsKey': base64.encode(tlsKey),
        'dataKey': base64.encode(dataKey),
        'syncKey': base64.encode(syncKey),
      };
}

/// Depo açılamadığında: yanlış parola veya bozulmuş dosya.
class KeystoreError implements Exception {
  KeystoreError(this.message);

  final String message;

  @override
  String toString() => 'KeystoreError: $message';
}

final _aes = AesGcm.with256bits();
const _aad = 'lumen-keystore-v1';

abstract final class Keystore {
  /// Sırları [passphrase] ile şifreleyip [file]'a yazar (atomik).
  static Future<void> write(
    File file,
    String passphrase,
    HubSecrets secrets, {
    KdfParams params = KdfParams.production,
  }) async {
    final salt = randomBytes(16);
    final key = await params.algorithm().deriveKeyFromPassword(
          password: passphrase,
          nonce: salt,
        );
    final box = await _aes.encrypt(
      utf8.encode(jsonEncode(secrets.toJson())),
      secretKey: key,
      aad: utf8.encode(_aad),
    );
    final json = {
      'version': 1,
      'kdf': {
        'alg': 'argon2id',
        ...params.toJson(),
        'salt': base64.encode(salt)
      },
      'cipher': {
        'alg': 'aes-256-gcm',
        'nonce': base64.encode(box.nonce),
        'ct': base64.encode(box.cipherText),
        'mac': base64.encode(box.mac.bytes),
      },
    };
    await writeAtomic(file, utf8.encode(jsonEncode(json)));
  }

  /// Depoyu açar. Yanlış parolada veya bozuk dosyada [KeystoreError].
  ///
  /// Eski sürümde yazılmış depoda eşitleme anahtarı yoksa üretilir ve depo
  /// aynı parola ve parametrelerle yeniden yazılır (geçiş).
  static Future<HubSecrets> open(File file, String passphrase) async {
    final (secrets, params) = await _read(file, passphrase);
    if (secrets.syncKey.isNotEmpty) return secrets;
    final migrated = secrets.withSyncKey(randomBytes(32));
    await write(file, passphrase, migrated, params: params);
    return migrated;
  }

  static Future<(HubSecrets, KdfParams)> _read(
    File file,
    String passphrase,
  ) async {
    if (!file.existsSync()) {
      throw KeystoreError('anahtar deposu bulunamadı: ${file.path}');
    }
    try {
      final json =
          jsonDecode(await file.readAsString()) as Map<String, Object?>;
      final kdf = json['kdf'] as Map<String, Object?>;
      final cipher = json['cipher'] as Map<String, Object?>;
      final key =
          await KdfParams.fromJson(kdf).algorithm().deriveKeyFromPassword(
                password: passphrase,
                nonce: base64.decode(kdf['salt'] as String),
              );
      final clear = await _aes.decrypt(
        SecretBox(
          base64.decode(cipher['ct'] as String),
          nonce: base64.decode(cipher['nonce'] as String),
          mac: Mac(base64.decode(cipher['mac'] as String)),
        ),
        secretKey: key,
        aad: utf8.encode(_aad),
      );
      return (
        HubSecrets.fromJson(
          jsonDecode(utf8.decode(clear)) as Map<String, Object?>,
        ),
        KdfParams.fromJson(kdf),
      );
    } on SecretBoxAuthenticationError {
      throw KeystoreError('parola yanlış veya anahtar deposu bozulmuş');
    } on FormatException catch (e) {
      throw KeystoreError('anahtar deposu okunamadı: ${e.message}');
    } on TypeError {
      throw KeystoreError('anahtar deposu biçimi geçersiz');
    }
  }
}

/// Dosyayı önce geçici bir dosyaya yazıp sonra yerine taşır; yarım yazım kalmaz.
Future<void> writeAtomic(File file, List<int> bytes) async {
  await file.parent.create(recursive: true);
  final tmp = File('${file.path}.tmp');
  await tmp.writeAsBytes(bytes, flush: true);
  // Windows'ta dizinleyici dosyayı kısa süre tutabilir (#26).
  await renameWithRetry(tmp, file.path);
}
