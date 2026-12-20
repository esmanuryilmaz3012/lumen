/// Anahtar-değer deposu ve şifreleme arayüzleri (ADR-030).
///
/// Tarayıcıda: IndexedDB + WebCrypto AES-256-GCM (dışa aktarılamaz anahtar).
/// Testlerde: bellek deposu + saf Dart AES-GCM. Üst katman ikisini de aynı
/// biçimde kullanır.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Ham metin değerler tutan kalıcı depo.
abstract interface class KeyValueStore {
  Future<String?> get(String key);
  Future<void> put(String key, String value);
  Future<void> delete(String key);
  Future<List<String>> keys();
}

/// Testler ve depo açılamadığında geçici çalışma için.
class MemoryStore implements KeyValueStore {
  final Map<String, String> _data = {};

  /// Testler: depodaki ham (şifreli) değer.
  Map<String, String> get raw => Map.unmodifiable(_data);

  @override
  Future<String?> get(String key) async => _data[key];

  @override
  Future<void> put(String key, String value) async => _data[key] = value;

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  Future<List<String>> keys() async => _data.keys.toList();
}

/// Kayıt şifreleyici. [aad] kaydın anahtarıdır: şifreli bir değer başka bir
/// anahtarın yerine konursa açılmaz.
abstract interface class RecordCipher {
  /// `nonce(12) ‖ şifreli metin ‖ etiket(16)`.
  Future<Uint8List> encrypt(Uint8List plain, Uint8List aad);
  Future<Uint8List> decrypt(Uint8List sealed, Uint8List aad);
}

/// Saf Dart AES-256-GCM (testler).
class DartAesCipher implements RecordCipher {
  DartAesCipher(this._key);

  static Future<DartAesCipher> random() async =>
      DartAesCipher(await AesGcm.with256bits().newSecretKey());

  final SecretKey _key;
  final _aes = AesGcm.with256bits();

  @override
  Future<Uint8List> encrypt(Uint8List plain, Uint8List aad) async {
    final box = await _aes.encrypt(plain, secretKey: _key, aad: aad);
    return Uint8List.fromList(box.concatenation());
  }

  @override
  Future<Uint8List> decrypt(Uint8List sealed, Uint8List aad) async {
    final box = SecretBox.fromConcatenation(
      sealed,
      nonceLength: 12,
      macLength: 16,
    );
    return Uint8List.fromList(
      await _aes.decrypt(box, secretKey: _key, aad: aad),
    );
  }
}

/// Kayıt açılamadı (anahtar değişmiş veya veri bozulmuş).
class StoreDecryptError implements Exception {
  StoreDecryptError(this.key, this.cause);
  final String key;
  final Object cause;
  @override
  String toString() => 'StoreDecryptError($key: $cause)';
}

/// JSON değerleri şifreli saklayan depo.
class EncryptedStore {
  EncryptedStore(this._store, this._cipher);

  final KeyValueStore _store;
  final RecordCipher _cipher;

  Future<Object?> read(String key) async {
    final raw = await _store.get(key);
    if (raw == null) return null;
    try {
      final plain = await _cipher.decrypt(base64Decode(raw), _aad(key));
      return jsonDecode(utf8.decode(plain));
    } on Object catch (e) {
      throw StoreDecryptError(key, e);
    }
  }

  Future<void> write(String key, Object? value) async {
    final plain = Uint8List.fromList(utf8.encode(jsonEncode(value)));
    final sealed = await _cipher.encrypt(plain, _aad(key));
    await _store.put(key, base64Encode(sealed));
  }

  Future<void> delete(String key) => _store.delete(key);

  Future<List<String>> keys() => _store.keys();

  static Uint8List _aad(String key) =>
      Uint8List.fromList(utf8.encode('lumen-web|$key'));
}
