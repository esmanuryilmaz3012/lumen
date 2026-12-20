/// Windows'ta ara sıra reddedilen `rename` için kısa beklemeli yeniden deneme
/// (#26).
///
/// Windows Defender ya da arama dizinleyicisi yeni yazılmış bir dosyayı kısa
/// süre açık tutabilir. Bu sırada yapılan `rename` "Erişim engellendi"
/// (`PathAccessException`) ile reddedilir. macOS ve Linux'ta bu olmaz;
/// orada tek deneme yapılır ve davranış değişmez.
library;

import 'dart:io';

/// Varsayılan beklemeler: toplam en fazla ~1,5 sn.
const renameRetryDelays = [
  Duration(milliseconds: 50),
  Duration(milliseconds: 100),
  Duration(milliseconds: 200),
  Duration(milliseconds: 400),
  Duration(milliseconds: 800),
];

/// [entity]'yi [newPath]'e taşır. [retry] açıksa (varsayılan: yalnızca
/// Windows'ta) `FileSystemException` alındığında [delays] kadar bekleyip
/// yeniden dener. Bütün denemeler başarısız olursa son hata olduğu gibi
/// fırlatılır. [renameFn] ve [sleep] yalnızca testler içindir.
Future<T> renameWithRetry<T extends FileSystemEntity>(
  T entity,
  String newPath, {
  bool? retry,
  List<Duration> delays = renameRetryDelays,
  Future<void> Function(Duration) sleep = Future<void>.delayed,
  Future<FileSystemEntity> Function(T entity, String newPath)? renameFn,
}) async {
  final doRename = renameFn ?? (T e, String p) => e.rename(p);
  final tries = (retry ?? Platform.isWindows) ? delays : const <Duration>[];
  for (var i = 0;; i++) {
    try {
      return await doRename(entity, newPath) as T;
    } on FileSystemException {
      if (i >= tries.length) rethrow;
      await sleep(tries[i]);
    }
  }
}
