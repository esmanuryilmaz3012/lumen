/// `.lumen` dosyası (§2.2, §2.4, ADR-016): aktarım paketinin parolayla
/// şifrelenmiş hâli. USB bellek, Bluetooth veya mesajlaşma ile taşınır.
///
/// Biçim: `LUMEN1\n` + parolalı zarfın JSON'u. İçteki paket gönderen cihazca
/// imzalıdır ([buildTransfer]); parola yalnızca gizliliği, imza kimliği sağlar.
library;

import 'dart:convert';

import 'sealed.dart';

const lumenFileMagic = 'LUMEN1\n';
const lumenFileExtension = '.lumen';

/// Parolanın en az uzunluğu (kullanıcı kararı).
const lumenPasswordMinLength = 10;

enum LumenPasswordProblem { tooShort, tooSimple }

/// Parola kuralı: en az 10 karakter; tek karakter tekrarı ve klavye/alfabe
/// dizileri ("1234567890", "abcdefghij", "qwertyuiop") reddedilir.
LumenPasswordProblem? lumenPasswordProblem(String password) {
  if (password.runes.length < lumenPasswordMinLength) {
    return LumenPasswordProblem.tooShort;
  }
  final lower = password.toLowerCase();
  if (lower.runes.toSet().length <= 2) return LumenPasswordProblem.tooSimple;
  const sequences = [
    '01234567890123456789',
    'abcdefghijklmnopqrstuvwxyz',
    'qwertyuiopasdfghjklzxcvbnm',
    'qwertyuıopğüasdfghjklşizxcvbnmöç',
  ];
  for (final s in sequences) {
    if (s.contains(lower) || _reverse(s).contains(lower)) {
      return LumenPasswordProblem.tooSimple;
    }
  }
  return null;
}

String _reverse(String s) => String.fromCharCodes(s.runes.toList().reversed);

/// Aktarım baytlarını `.lumen` dosyasına çevirir.
Future<List<int>> encodeLumenFile(
  List<int> transfer,
  String password, {
  PasswordKdfParams params = PasswordKdfParams.production,
}) async {
  if (lumenPasswordProblem(password) != null) {
    throw ArgumentError('parola kurala uymuyor');
  }
  final box = await sealWithPassword(password, transfer, params: params);
  return utf8.encode(lumenFileMagic + jsonEncode(box.toJson()));
}

/// Dosya `.lumen` biçiminde mi?
bool isLumenFile(List<int> bytes) {
  final magic = utf8.encode(lumenFileMagic);
  if (bytes.length < magic.length) return false;
  for (var i = 0; i < magic.length; i++) {
    if (bytes[i] != magic[i]) return false;
  }
  return true;
}

/// `.lumen` dosyasını açar; aktarım baytlarını döndürür. Yanlış parola ya da
/// bozuk dosya: [SealError].
Future<List<int>> decodeLumenFile(List<int> file, String password) async {
  if (!isLumenFile(file)) throw SealError('Lumen dosyası değil');
  final SealedBox box;
  try {
    box = SealedBox.fromJson(
      jsonDecode(utf8.decode(file.sublist(lumenFileMagic.length)))
          as Map<String, Object?>,
    );
  } on SealError {
    rethrow;
  } on Object {
    throw SealError('dosya bozuk');
  }
  return openWithPassword(password, box);
}
