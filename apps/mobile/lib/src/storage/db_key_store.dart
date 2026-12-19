/// Yerel veritabanı anahtarının saklandığı yer (ADR-015).
///
/// Anahtar 32 rastgele bayttır ve yalnızca işletim sisteminin güvenli
/// deposunda durur: Android Keystore, iOS Keychain. Veritabanı dosyası
/// kopyalansa bile anahtar olmadan okunamaz.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class DbKeyStore {
  /// Kayıtlı anahtar; yoksa `null`.
  Future<Uint8List?> read();

  /// Yeni anahtar üretir, kaydeder ve döndürür.
  Future<Uint8List> create();
}

Uint8List randomKey() {
  final rnd = Random.secure();
  return Uint8List.fromList(List.generate(32, (_) => rnd.nextInt(256)));
}

class SecureDbKeyStore implements DbKeyStore {
  SecureDbKeyStore([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            // Yalnızca bu cihazda; yedekle başka cihaza taşınmaz.
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );

  static const _name = 'lumen.db.key.v1';
  final FlutterSecureStorage _storage;

  @override
  Future<Uint8List?> read() async {
    final v = await _storage.read(key: _name);
    return v == null ? null : base64Decode(v);
  }

  @override
  Future<Uint8List> create() async {
    final key = randomKey();
    await _storage.write(key: _name, value: base64Encode(key));
    return key;
  }
}

/// Testler için bellekte tutulan anahtar.
class MemoryDbKeyStore implements DbKeyStore {
  Uint8List? key;

  @override
  Future<Uint8List?> read() async => key;

  @override
  Future<Uint8List> create() async => key = randomKey();
}
