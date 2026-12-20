import 'dart:io';

import 'package:lumen_hub/src/crypto/keystore.dart' show writeAtomic;
import 'package:lumen_hub/src/util/fs_retry.dart';
import 'package:test/test.dart';

/// #26: Windows'ta dizinleyici yeni dosyayı kısa süre tutunca `rename`
/// reddedilir. Windows davranışı `retry: true` ve sahte `renameFn` ile
/// taklit edilir; bu testler her platformda çalışır.
void main() {
  late Directory dir;
  late File src;
  late String dest;
  late List<Duration> slept;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('lumen-fs-retry');
    src = File('${dir.path}/a.tmp')..writeAsStringSync('yeni');
    dest = '${dir.path}/a';
    File(dest).writeAsStringSync('eski');
    slept = [];
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> sleep(Duration d) async => slept.add(d);

  /// İlk [failures] çağrıda Windows'taki hatayı verir, sonra gerçek rename.
  Future<FileSystemEntity> Function(File, String) flaky(
    int failures,
    List<int> calls,
  ) =>
      (File f, String p) async {
        calls.add(1);
        if (calls.length <= failures) {
          throw PathAccessException(
            f.path,
            const OSError('Erişim engellendi', 5),
            'Cannot rename file to \'$p\'',
          );
        }
        return f.rename(p);
      };

  test('birkaç kez reddedilip sonra başarılı olan rename tamamlanır', () async {
    final calls = <int>[];
    final moved = await renameWithRetry(src, dest,
        retry: true, sleep: sleep, renameFn: flaky(3, calls));
    expect(calls, hasLength(4));
    expect(slept, renameRetryDelays.take(3));
    expect(moved.path, dest);
    expect(File(dest).readAsStringSync(), 'yeni');
    expect(src.existsSync(), isFalse);
  });

  test('hep reddedilirse son hata olduğu gibi fırlatılır', () async {
    final calls = <int>[];
    await expectLater(
      renameWithRetry(src, dest,
          retry: true, sleep: sleep, renameFn: flaky(99, calls)),
      throwsA(isA<PathAccessException>()),
    );
    expect(calls, hasLength(1 + renameRetryDelays.length));
    expect(slept, renameRetryDelays);
    expect(File(dest).readAsStringSync(), 'eski', reason: 'hedef bozulmaz');
  });

  test('retry kapalıyken (macOS/Linux) ilk hatada hemen fırlatılır', () async {
    final calls = <int>[];
    await expectLater(
      renameWithRetry(src, dest,
          retry: false, sleep: sleep, renameFn: flaky(1, calls)),
      throwsA(isA<PathAccessException>()),
    );
    expect(calls, hasLength(1));
    expect(slept, isEmpty);
  });

  test('dosya sistemi dışı hata yeniden denenmez', () async {
    var calls = 0;
    await expectLater(
      renameWithRetry(src, dest, retry: true, sleep: sleep,
          renameFn: (File f, String p) async {
        calls++;
        throw StateError('başka bir hata');
      }),
      throwsStateError,
    );
    expect(calls, 1);
    expect(slept, isEmpty);
  });

  test('klasör adlandırması da yeniden denenir (yedek)', () async {
    final from = Directory('${dir.path}/yedek.tmp')..createSync();
    File('${from.path}/x').writeAsStringSync('1');
    var calls = 0;
    final moved = await renameWithRetry(from, '${dir.path}/yedek',
        retry: true, sleep: sleep, renameFn: (Directory d, String p) async {
      if (++calls == 1) {
        throw FileSystemException(
            'Cannot rename', d.path, const OSError('Erişim engellendi', 5));
      }
      return d.rename(p);
    });
    expect(calls, 2);
    expect(File('${moved.path}/x').readAsStringSync(), '1');
  });

  test('writeAtomic içeriği yazar, .tmp bırakmaz', () async {
    final f = File('${dir.path}/alt/durum.enc');
    await writeAtomic(f, [1, 2, 3]);
    await writeAtomic(f, [4, 5]);
    expect(f.readAsBytesSync(), [4, 5]);
    expect(File('${f.path}.tmp').existsSync(), isFalse);
  });
}
