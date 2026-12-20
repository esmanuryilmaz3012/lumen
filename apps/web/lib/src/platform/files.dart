/// Dosya işleri: seçme, indirme, yazdırma ve `.lumen` şifrelemesi.
///
/// Tarayıcıda `<input type=file>`, Blob indirme, yazdırma penceresi ve Web
/// Worker; testlerde bellek içi karşılıkları ([MemoryFiles]). Ekranlar bu
/// arayüzle çalışır, tarayıcıya doğrudan dokunmaz.
library;

import 'package:lumen_core/lumen_core.dart';

/// Seçilen dosya.
class PickedFile {
  const PickedFile(this.name, this.bytes);
  final String name;
  final List<int> bytes;
}

/// `.lumen` şifreleme işi başarısız: yanlış parola ya da bozuk dosya.
class LumenCodecError implements Exception {
  LumenCodecError(this.reason);

  /// `seal` (parola yanlış/dosya bozuk), `not_lumen` ya da `worker` (işçi
  /// yüklenemedi).
  final String reason;
  @override
  String toString() => 'LumenCodecError($reason)';
}

abstract interface class FileIo {
  /// Kullanıcıya dosya seçtirir; vazgeçerse `null`. [accept]: `.csv,.xlsx`.
  Future<PickedFile?> pick(String accept);

  /// Dosyayı indirir.
  void save(String name, List<int> bytes, String mimeType);

  /// HTML belgesini yazdırma penceresiyle açar (öğretmen PDF'e kaydedebilir).
  Future<void> printHtml(String html);

  /// Aktarım baytlarını `.lumen` dosyasına çevirir (Argon2id; tarayıcıda
  /// ana iş parçacığının dışında).
  Future<List<int>> encodeLumen(List<int> transfer, String password);

  /// `.lumen` dosyasını açar.
  Future<List<int>> decodeLumen(List<int> file, String password);
}

/// Testler ve tarayıcı dışı: seçilecek dosyalar sıraya konur, indirilenler ve
/// yazdırılanlar saklanır. Şifreleme core'la, verilen parametrelerle yapılır.
class MemoryFiles implements FileIo {
  MemoryFiles({this.kdf = PasswordKdfParams.production});

  final PasswordKdfParams kdf;
  final List<PickedFile?> toPick = [];
  final List<PickedFile> saved = [];
  final List<String> printed = [];

  @override
  Future<PickedFile?> pick(String accept) async =>
      toPick.isEmpty ? null : toPick.removeAt(0);

  @override
  void save(String name, List<int> bytes, String mimeType) =>
      saved.add(PickedFile(name, bytes));

  @override
  Future<void> printHtml(String html) async => printed.add(html);

  @override
  Future<List<int>> encodeLumen(List<int> transfer, String password) =>
      encodeLumenFile(transfer, password, params: kdf);

  @override
  Future<List<int>> decodeLumen(List<int> file, String password) async {
    if (!isLumenFile(file)) throw LumenCodecError('not_lumen');
    try {
      return await decodeLumenFile(file, password);
    } on SealError {
      throw LumenCodecError('seal');
    }
  }
}
