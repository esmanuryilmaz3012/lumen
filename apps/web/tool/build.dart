/// Web uygulamasını tek komutla derler (ADR-030, ADR-032):
///
/// 1. `flutter build web --wasm --no-web-resources-cdn` (CanvasKit ve yazı
///    tipleri uygulamayla gelir; internet gerekmez),
/// 2. `.lumen` şifreleme işçisi `worker/lumen_kdf_worker.dart` →
///    `build/web/lumen_kdf_worker.js` (`dart compile js`).
///
/// Kullanım (`apps/web` içinde): `dart run tool/build.dart`
library;

import 'dart:io';

Future<void> main() async {
  final shell = Platform.isWindows;
  await _run('flutter', [
    'build',
    'web',
    '--wasm',
    '--no-web-resources-cdn',
  ], shell: shell);
  const out = 'build/web/lumen_kdf_worker.js';
  await _run(Platform.resolvedExecutable, [
    'compile',
    'js',
    '-O2',
    '--no-source-maps',
    '-o',
    out,
    'worker/lumen_kdf_worker.dart',
  ]);
  // Derleyicinin yan dosyası sunulmaz ve önbelleğe girmez.
  final deps = File('$out.deps');
  if (deps.existsSync()) deps.deleteSync();
  stdout.writeln('Hazır: build/web (işçi: $out)');
}

Future<void> _run(String exe, List<String> args, {bool shell = false}) async {
  stdout.writeln('> $exe ${args.join(' ')}');
  final p = await Process.start(
    exe,
    args,
    runInShell: shell,
    mode: ProcessStartMode.inheritStdio,
  );
  final code = await p.exitCode;
  if (code != 0) {
    stderr.writeln('Başarısız ($code): $exe');
    exit(code);
  }
}
