/// Sahte okul verisiyle deneme hub'ı kurar (A-2). Tüm adlar ve numaralar
/// uydurmadır; gerçek okul verisiyle kullanılmaz.
///
/// Kullanım (depo kökünden):
///
///     dart run scripts/seed-data/bin/seed.dart --data-dir <boş klasör>
///
/// Hub anahtar deposu parolası, admin ve öğretmen şifre/PIN'leri sorulur ve
/// hiçbir yere yazılmaz. `--demo` ile hiçbir şey sorulmaz: README'deki herkese
/// açık demo girişleri ve davet kodları kullanılır. Sonra: `lumen_hub --data-dir <klasör> serve`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/hub.dart';
import 'package:lumen_seed/seed_data.dart';

Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addOption('data-dir', help: 'Yeni hub klasörü (boş olmalı)')
    ..addOption('today',
        help: 'Verinin biteceği gün, YYYY-AA-GG (varsayılan: bugün)')
    ..addFlag('demo',
        negatable: false,
        help: 'README\'deki herkese açık giriş bilgileri ve davet kodlarıyla '
            'kurar (yalnızca deneme)')
    ..addFlag('help', abbr: 'h', negatable: false);
  final ArgResults opts;
  try {
    opts = parser.parse(args);
  } on FormatException catch (e) {
    _fail(e.message);
  }
  final dir = opts.option('data-dir');
  if (opts.flag('help') || dir == null) {
    stdout
      ..writeln('Sahte okul verisiyle deneme hub\'ı kurar.\n')
      ..writeln(parser.usage);
    exit(dir == null && !opts.flag('help') ? 64 : 0);
  }
  final todayText = opts.option('today');
  final now = DateTime.now();
  final today = todayText == null
      ? DateTime.utc(now.year, now.month, now.day)
      : parseDay(todayText);

  final paths = HubPaths(Directory(dir));
  if (paths.isSetUp) _fail('bu klasörde zaten bir hub var: $dir');

  stdout.writeln('Sahte veri: uydurma adlar ve numaralar. Gerçek okulda '
      'kullanmayın.\n');
  final demo = opts.flag('demo');
  final passphrase = demo
      ? demoPassphrase
      : Platform.environment['LUMEN_HUB_PASSPHRASE'] ??
          _askNew('Hub anahtar deposu parolası (en az 12 karakter)',
              passphraseProblem);
  final adminPassword = demo
      ? demoAdminPassword
      : _askNew('Müdür (admin) şifresi (en az 8 karakter)', passwordProblem);
  final adminPin =
      demo ? demoAdminPin : _askNew('Müdür PIN (4–6 rakam)', pinProblem);
  final teacherPassword = demo
      ? demoTeacherPassword
      : _askNew(
          'Deneme öğretmenlerinin şifresi (en az 8 karakter)', passwordProblem);
  final teacherPin = demo
      ? demoTeacherPin
      : _askNew('Deneme öğretmenlerinin PIN\'i (4–6 rakam)', pinProblem);

  stdout.writeln('\nHub kuruluyor ve dolduruluyor. '
      'Bu birkaç dakika sürebilir, pencereyi kapatmayın…');
  await setupHub(
    paths: paths,
    schoolName: schoolName,
    adminUsername: adminUsername,
    adminDisplayName: adminDisplayName,
    adminPassword: adminPassword,
    adminPin: adminPin,
    passphrase: passphrase,
  );
  final hub = await HubRuntime.open(paths, passphrase);
  final school = generateSchool(today: today);
  final summary = await seedHub(
    hub,
    school,
    teacherPassword: teacherPassword,
    teacherPin: teacherPin,
  );
  if (demo) await openDemoInvites(hub, school);
  stdout
    ..writeln('\nHazır: ${summary.classes} sınıf, ${summary.students} öğrenci, '
        '${summary.guardians} veli, ${summary.events} olay.')
    ..writeln('Müdür kullanıcı adı: $adminUsername')
    ..writeln('Öğretmenler: ${[
      for (final c in school.classes) '${c.teacherUsername} (${c.name})',
    ].join(', ')}')
    ..writeln(demo
        ? 'Hub parolası: $passphrase\n'
            'Şifreler, PIN\'ler ve davet kodları: README, "Demo giriş bilgileri"'
        : '')
    ..writeln('\nBaşlatmak için: lumen_hub --data-dir $dir serve');
  exit(0);
}

Never _fail(String message) {
  stderr.writeln('Hata: $message');
  exit(64);
}

String _askSecret(String prompt) {
  stdout.write('$prompt: ');
  final interactive = stdin.hasTerminal;
  if (interactive) stdin.echoMode = false;
  try {
    final line = stdin.readLineSync(encoding: utf8);
    if (line == null) _fail('girdi kesildi');
    return line;
  } finally {
    if (interactive) {
      stdin.echoMode = true;
      stdout.writeln();
    }
  }
}

String _askNew(String prompt, String? Function(String) check) {
  while (true) {
    final first = _askSecret(prompt);
    final problem = check(first);
    if (problem != null) {
      if (!stdin.hasTerminal) _fail(problem);
      stderr.writeln('  ✗ $problem — tekrar deneyin.');
      continue;
    }
    if (!stdin.hasTerminal) return first;
    if (_askSecret('Tekrar') == first) return first;
    stderr.writeln('  ✗ eşleşmedi — tekrar deneyin.');
  }
}
