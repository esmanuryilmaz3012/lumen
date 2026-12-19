/// Eşitleme yüklerinin şifreli zarfı (§2.4, ADR-016).
///
/// Cihaz ile hub arasındaki her eşitleme yükü HTTPS'in **üstüne** ayrıca
/// şifrelenir. Model, HPKE'nin "base" kipine benzer:
///
/// - Alıcının (hub) uzun ömürlü bir X25519 anahtarı vardır; açık anahtarı
///   eşleşmede sabitlenir.
/// - Gönderen her istek için **tek kullanımlık** bir X25519 anahtarı üretir.
///   Ortak sır HKDF-SHA256 ile iki ayrı anahtara açılır: istek ve yanıt.
///   Böylece aynı anahtar iki yönde kullanılmaz.
/// - Şifre AES-256-GCM'dir; başlık (sürüm, anahtar türü, tek kullanımlık açık
///   anahtar) ek doğrulanmış veri (AAD) olarak bağlanır: başlıkla oynanırsa
///   zarf açılmaz.
///
/// QR aktarımı (Adım 5b) aynı zarfı kullanır: alıcı telefon kendi açık
/// anahtarını QR ile gösterir.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:meta/meta.dart';

import '../roster/roster_signer.dart' show keyIdOf;
import '../util/canonical_json.dart';

const _info = 'lumen-sync-v1';
const _version = 1;

final _x25519 = X25519();
final _aes = AesGcm.with256bits();
final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

/// Zarf açılamadı: yanlış alıcı, bozulmuş veri veya oynanmış başlık.
class SealError implements Exception {
  SealError(this.message);

  final String message;

  @override
  String toString() => 'SealError: $message';
}

/// Şifreli zarf: JSON olarak taşınır.
@immutable
class SealedBox {
  SealedBox({
    required Map<String, Object?> header,
    required this.nonce,
    required this.cipherText,
    required this.mac,
  }) : header = Map.unmodifiable(header);

  factory SealedBox.fromJson(Map<String, Object?> json) {
    try {
      final header = Map<String, Object?>.from(json['header']! as Map);
      if (header['v'] != _version) {
        throw SealError('desteklenmeyen zarf sürümü: ${header['v']}');
      }
      return SealedBox(
        header: header,
        nonce: base64.decode(json['nonce']! as String),
        cipherText: base64.decode(json['ct']! as String),
        mac: base64.decode(json['mac']! as String),
      );
    } on SealError {
      rethrow;
    } on Object {
      throw SealError('zarf biçimi geçersiz');
    }
  }

  final Map<String, Object?> header;
  final List<int> nonce;
  final List<int> cipherText;
  final List<int> mac;

  List<int> get _aad => _aadOf(header);

  static List<int> _aadOf(Map<String, Object?> header) =>
      utf8.encode(canonicalJson(header));

  Map<String, Object?> toJson() => {
        'header': header,
        'nonce': base64.encode(nonce),
        'ct': base64.encode(cipherText),
        'mac': base64.encode(mac),
      };

  static Future<SealedBox> _seal(
    Map<String, Object?> header,
    SecretKey key,
    List<int> plaintext,
  ) async {
    final enc = await _aes.encrypt(
      plaintext,
      secretKey: key,
      aad: _aadOf(header),
    );
    return SealedBox(
      header: header,
      nonce: enc.nonce,
      cipherText: enc.cipherText,
      mac: enc.mac.bytes,
    );
  }

  Future<List<int>> _open(SecretKey key) async {
    try {
      return await _aes.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
        secretKey: key,
        aad: _aad,
      );
    } on SecretBoxAuthenticationError {
      throw SealError('zarf açılamadı (yanlış anahtar veya bozulmuş veri)');
    }
  }
}

/// Uzun ömürlü X25519 anahtar çifti: hub'ın eşitleme anahtarı veya QR'da
/// alıcı telefonun tek kullanımlık anahtarı.
class SyncKeyPair {
  SyncKeyPair._(this._keyPair, this.publicKey, this.keyId);

  static Future<SyncKeyPair> generate() async =>
      _from(await _x25519.newKeyPair());

  /// 32 baytlık tohumdan (hub anahtar deposu).
  static Future<SyncKeyPair> fromSeed(List<int> seed) async =>
      _from(await _x25519.newKeyPairFromSeed(seed));

  static Future<SyncKeyPair> _from(SimpleKeyPair kp) async {
    final pub = await kp.extractPublicKey();
    return SyncKeyPair._(kp, pub, await keyIdOf(pub));
  }

  final SimpleKeyPair _keyPair;
  final SimplePublicKey publicKey;

  /// Açık anahtarın kısa kimliği; zarf başlığında alıcıyı belirtir.
  final String keyId;

  String get publicKeyBase64 => base64.encode(publicKey.bytes);

  /// Bu anahtara gönderilmiş isteği açar.
  Future<OpenedRequest> openRequest(SealedBox box) async {
    final h = box.header;
    if (h['kdf'] != 'x25519' || h['dir'] != 'req') {
      throw SealError('beklenmeyen zarf türü');
    }
    if (h['rcpt'] != keyId) throw SealError('zarf başka bir alıcıya ait');
    final List<int> epk;
    try {
      epk = base64.decode(h['epk']! as String);
    } on Object {
      throw SealError('zarf başlığı geçersiz');
    }
    final keys = await _deriveKeys(
      senderPublic: epk,
      recipientPublic: publicKey.bytes,
      local: _keyPair,
      remote: SimplePublicKey(epk, type: KeyPairType.x25519),
    );
    return OpenedRequest._(await box._open(keys.request), keys.response, h);
  }
}

/// Açılmış istek: yanıt aynı oturumun yanıt anahtarıyla şifrelenir.
class OpenedRequest {
  OpenedRequest._(this.plaintext, this._responseKey, this._requestHeader);

  final List<int> plaintext;
  final SecretKey _responseKey;
  final Map<String, Object?> _requestHeader;

  Map<String, Object?> get json =>
      jsonDecode(utf8.decode(plaintext)) as Map<String, Object?>;

  Future<SealedBox> sealResponse(List<int> plaintext) => SealedBox._seal(
        {
          'v': _version,
          'kdf': 'x25519',
          'dir': 'res',
          'epk': _requestHeader['epk'],
        },
        _responseKey,
        plaintext,
      );

  Future<SealedBox> sealResponseJson(Object? json) =>
      sealResponse(utf8.encode(jsonEncode(json)));
}

/// Gönderilmiş istek: yalnızca bu istek onun yanıtını açabilir.
class SealedRequest {
  SealedRequest._(this.box, this._responseKey);

  final SealedBox box;
  final SecretKey _responseKey;

  Future<List<int>> openResponse(SealedBox response) async {
    final h = response.header;
    if (h['kdf'] != 'x25519' ||
        h['dir'] != 'res' ||
        h['epk'] != box.header['epk']) {
      throw SealError('yanıt bu isteğe ait değil');
    }
    return response._open(_responseKey);
  }

  Future<Map<String, Object?>> openResponseJson(SealedBox response) async =>
      jsonDecode(utf8.decode(await openResponse(response)))
          as Map<String, Object?>;
}

/// [recipient] açık anahtarına bir istek şifreler.
Future<SealedRequest> sealRequest(
  SimplePublicKey recipient,
  List<int> plaintext,
) async {
  final eph = await _x25519.newKeyPair();
  final epk = (await eph.extractPublicKey()).bytes;
  final keys = await _deriveKeys(
    senderPublic: epk,
    recipientPublic: recipient.bytes,
    local: eph,
    remote: recipient,
  );
  final box = await SealedBox._seal(
    {
      'v': _version,
      'kdf': 'x25519',
      'dir': 'req',
      'epk': base64.encode(epk),
      'rcpt': await keyIdOf(recipient),
    },
    keys.request,
    plaintext,
  );
  return SealedRequest._(box, keys.response);
}

Future<SealedRequest> sealRequestJson(
        SimplePublicKey recipient, Object? json) =>
    sealRequest(recipient, utf8.encode(jsonEncode(json)));

/// Base64 X25519 açık anahtarı.
SimplePublicKey syncPublicKeyFrom(String base64Key) {
  final bytes = base64.decode(base64Key);
  if (bytes.length != 32) {
    throw SealError('X25519 açık anahtarı 32 bayt olmalı');
  }
  return SimplePublicKey(bytes, type: KeyPairType.x25519);
}

Future<({SecretKey request, SecretKey response})> _deriveKeys({
  required List<int> senderPublic,
  required List<int> recipientPublic,
  required SimpleKeyPair local,
  required SimplePublicKey remote,
}) async {
  final shared = await _x25519.sharedSecretKey(
    keyPair: local,
    remotePublicKey: remote,
  );
  final sharedBytes = await shared.extractBytes();
  // Düşük dereceli nokta: ortak sır sıfır çıkar; böyle bir anahtar reddedilir.
  if (sharedBytes.every((b) => b == 0)) {
    throw SealError('geçersiz açık anahtar');
  }
  final salt = [...senderPublic, ...recipientPublic];
  Future<SecretKey> derive(String label) => _hkdf.deriveKey(
        secretKey: shared,
        nonce: salt,
        info: utf8.encode('$_info|$label'),
      );
  return (request: await derive('req'), response: await derive('res'));
}

// ------------------------------------------------------- parolalı zarf

/// Parolalı zarfın Argon2id parametreleri; başlığa yazılır.
@immutable
class PasswordKdfParams {
  const PasswordKdfParams({required this.memoryKib, required this.iterations});

  /// `.lumen` dosyası (ADR-016): 64 MiB, 3 tur.
  static const production = PasswordKdfParams(memoryKib: 65536, iterations: 3);

  /// Yalnızca testler.
  static const testing = PasswordKdfParams(memoryKib: 64, iterations: 1);

  final int memoryKib;
  final int iterations;
}

/// Açarken kabul edilen en büyük değerler: kötü niyetli bir dosya cihazın
/// belleğini tüketemesin.
const _maxKdfMemoryKib = 262144;
const _maxKdfIterations = 10;

Future<SecretKey> _passwordKey(
  String password,
  List<int> salt,
  int memoryKib,
  int iterations,
) =>
    Argon2id(
      parallelism: 1,
      memory: memoryKib,
      iterations: iterations,
      hashLength: 32,
    ).deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );

/// Baytları parolayla şifreler (Argon2id + AES-256-GCM).
Future<SealedBox> sealWithPassword(
  String password,
  List<int> plaintext, {
  PasswordKdfParams params = PasswordKdfParams.production,
}) async {
  final salt = SecretKeyData.random(length: 16).bytes;
  final header = {
    'v': _version,
    'kdf': 'argon2id',
    'm': params.memoryKib,
    't': params.iterations,
    'p': 1,
    'salt': base64.encode(salt),
  };
  final key = await _passwordKey(
    password,
    salt,
    params.memoryKib,
    params.iterations,
  );
  return SealedBox._seal(header, key, plaintext);
}

/// Parolalı zarfı açar. Yanlış parola: [SealError].
Future<List<int>> openWithPassword(String password, SealedBox box) async {
  final h = box.header;
  final m = h['m'];
  final t = h['t'];
  final List<int> salt;
  try {
    salt = base64.decode(h['salt']! as String);
  } on Object {
    throw SealError('zarf başlığı geçersiz');
  }
  if (h['kdf'] != 'argon2id' ||
      h['p'] != 1 ||
      m is! int ||
      t is! int ||
      m < 8 ||
      m > _maxKdfMemoryKib ||
      t < 1 ||
      t > _maxKdfIterations ||
      salt.length < 16) {
    throw SealError('desteklenmeyen parola parametreleri');
  }
  return box._open(await _passwordKey(password, salt, m, t));
}
