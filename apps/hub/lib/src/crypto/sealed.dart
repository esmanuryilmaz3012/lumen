import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

final _aes = AesGcm.with256bits();

/// Veri anahtarıyla (DEK) AES-256-GCM: `nonce(12) | ct | mac(16)` tek bayt dizisi.
///
/// [aad] şifrelenmez ama doğrulanır; kaydın bağlamını (dosya, sıra no) bağlar.
Future<Uint8List> seal(
  SecretKey key,
  List<int> clear, {
  List<int> aad = const [],
}) async {
  final box = await _aes.encrypt(clear, secretKey: key, aad: aad);
  return Uint8List.fromList(box.concatenation());
}

/// [seal] ile şifrelenmiş veriyi açar; değiştirilmişse
/// [SecretBoxAuthenticationError] fırlatır.
Future<Uint8List> open(
  SecretKey key,
  List<int> sealed, {
  List<int> aad = const [],
}) async {
  final box = SecretBox.fromConcatenation(
    sealed,
    nonceLength: _aes.nonceLength,
    macLength: _aes.macAlgorithm.macLength,
  );
  return Uint8List.fromList(await _aes.decrypt(box, secretKey: key, aad: aad));
}

Future<Uint8List> sealJson(
  SecretKey key,
  Object? json, {
  List<int> aad = const [],
}) =>
    seal(key, utf8.encode(jsonEncode(json)), aad: aad);

Future<Object?> openJson(
  SecretKey key,
  List<int> sealed, {
  List<int> aad = const [],
}) async =>
    jsonDecode(utf8.decode(await open(key, sealed, aad: aad)));
