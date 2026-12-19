import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:lumen_hub/hub.dart';
import 'package:lumen_hub/src/pki/local_ca.dart' show hubIpAddresses;

/// Yalnızca geliştirme ve CI içindir; üretimde parola her açılışta sorulur (ADR-014).
const passphraseEnv = 'LUMEN_HUB_PASSPHRASE';

const _advertiseHelp =
    'QR\'da birincil adres olarak gösterilecek LAN IPv4 adresi '
    '(otomatik seçim yanlışsa; ör. sanal makine bağdaştırıcısı)';

Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addOption('data-dir',
        help: 'Veri klasörü (varsayılan: işletim sistemine göre)')
    ..addFlag('help', abbr: 'h', negatable: false);
  parser.addCommand(
    'setup',
    ArgParser()
      ..addOption('school', help: 'Okul adı')
      ..addOption('admin-user', help: 'Admin kullanıcı adı')
      ..addOption('admin-name', help: 'Admin görünen adı'),
  );
  parser.addCommand(
    'serve',
    ArgParser()
      ..addOption('host', defaultsTo: '0.0.0.0', help: 'Dinlenecek adres')
      ..addOption('https-port', defaultsTo: '8443')
      ..addOption('http-port', defaultsTo: '8080', help: 'CA indirme sayfası')
      ..addOption('advertise', help: _advertiseHelp),
  );
  parser.addCommand(
    'pairing',
    ArgParser()
      ..addOption('https-port', defaultsTo: '8443')
      ..addOption('http-port', defaultsTo: '8080')
      ..addOption('advertise', help: _advertiseHelp),
  );

  final ArgResults parsed;
  try {
    parsed = parser.parse(args);
  } on FormatException catch (e) {
    _fail('${e.message}\n\n${_usage(parser)}');
  }
  final command = parsed.command;
  if (parsed.flag('help') || command == null) {
    stdout.writeln(_usage(parser));
    return;
  }

  final dataDir = parsed.option('data-dir');
  final paths = dataDir == null
      ? HubPaths.platformDefault()
      : HubPaths(Directory(dataDir));

  try {
    switch (command.name) {
      case 'setup':
        await _setup(paths, command);
      case 'serve':
        await _serve(paths, command);
      case 'pairing':
        await _pairing(paths, command);
    }
  } on HubSetupError catch (e) {
    _fail(e.message);
  }
}

String _usage(ArgParser parser) => '''
Lumen Hub

Kullanım: lumen_hub [--data-dir <klasör>] <komut>

Komutlar:
  setup     İlk kurulum: anahtarlar, yerel CA ve admin hesabı
  serve     Hub'ı başlatır (HTTPS 8443, CA indirme sayfası HTTP 8080)
  pairing   Cihaz eşleşmesi için QR içeriğini yazdırır

${parser.usage}''';

Never _fail(String message) {
  stderr.writeln('Hata: $message');
  exit(1);
}

Future<void> _setup(HubPaths paths, ArgResults cmd) async {
  stdout.writeln('Lumen Hub kurulumu — veri klasörü: ${paths.root.path}\n');
  final school = cmd.option('school') ?? _ask('Okul adı');
  final adminUser = cmd.option('admin-user') ?? _ask('Admin kullanıcı adı');
  final adminName = cmd.option('admin-name') ?? _ask('Admin görünen adı');
  final password = _askNew('Admin şifresi (en az 8 karakter)');
  final pin = _askNew('Admin PIN (4–6 rakam)');
  stdout.writeln(
    '\nAnahtar deposu parolası hub her açıldığında sorulur ve hiçbir yere '
    'kaydedilmez. Unutulursa hub verisi açılamaz; güvenli bir yerde saklayın.',
  );
  final passphrase = Platform.environment[passphraseEnv] ??
      _askNew('Anahtar deposu parolası (en az 12 karakter)');

  stdout.writeln('\nAnahtarlar üretiliyor…');
  final info = await setupHub(
    paths: paths,
    schoolName: school,
    adminUsername: adminUser,
    adminDisplayName: adminName,
    adminPassword: password,
    adminPin: pin,
    passphrase: passphrase,
  );
  stdout
    ..writeln('\nKurulum tamamlandı.')
    ..writeln('Hub kimliği:        ${info.hubId}')
    ..writeln('CA parmak izi:      ${info.caFingerprint}')
    ..writeln('Roster anahtar id:  ${info.rosterKeyId}')
    ..writeln('\nBaşlatmak için: lumen_hub serve');
}

Future<void> _serve(HubPaths paths, ArgResults cmd) async {
  final passphrase = Platform.environment[passphraseEnv] ??
      _askSecret('Anahtar deposu parolası');
  if (Platform.environment.containsKey(passphraseEnv)) {
    stderr.writeln(
      'Uyarı: parola $passphraseEnv ortam değişkeninden okundu. '
      'Bu yalnızca geliştirme içindir.',
    );
  }
  final hub = await HubRuntime.open(paths, passphrase);
  final httpsPort = _port(cmd, 'https-port');
  final httpPort = _port(cmd, 'http-port');
  final addresses = await hubIpAddresses();
  final advertise = _advertise(cmd, addresses);
  final servers = await startHub(
    hub,
    address: InternetAddress(cmd.option('host')!),
    httpsPort: httpsPort,
    httpPort: httpPort,
    certificateAddresses: addresses,
  );
  final pairing = hub.info.pairingPayload(
    addresses: addresses,
    httpsPort: servers.https.port,
    httpPort: servers.http.port,
    advertise: advertise,
  );
  stdout
    ..writeln('Lumen Hub çalışıyor — ${hub.info.schoolName}')
    ..writeln('  API (HTTPS):        ${pairing['url']}/api/v1/')
    ..writeln(
        '  CA indirme (HTTP):  ${(pairing['caUrl']! as String).replaceFirst('/ca.pem', '/')}')
    ..writeln('  CA parmak izi:      ${hub.info.caFingerprint}')
    ..writeln('Durdurmak için Ctrl+C.');

  final done = Completer<void>();
  void stop(ProcessSignal _) {
    if (!done.isCompleted) done.complete();
  }

  ProcessSignal.sigint.watch().listen(stop);
  if (!Platform.isWindows) ProcessSignal.sigterm.watch().listen(stop);
  await done.future;
  stdout.writeln('Kapatılıyor…');
  await servers.close();
  exit(0);
}

Future<void> _pairing(HubPaths paths, ArgResults cmd) async {
  final info = HubInfo.read(paths);
  final addresses = await hubIpAddresses();
  final payload = info.pairingPayload(
    addresses: addresses,
    httpsPort: _port(cmd, 'https-port'),
    httpPort: _port(cmd, 'http-port'),
    advertise: _advertise(cmd, addresses),
  );
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(payload));
}

/// Sertifikada olmayan bir adres QR'a yazılırsa TLS kırılır; bu yüzden
/// yalnızca hub'ın kendi adreslerinden biri kabul edilir.
String? _advertise(ArgResults cmd, List<InternetAddress> addresses) {
  final value = cmd.option('advertise');
  if (value == null) return null;
  if (!addresses.any((a) => a.address == value && !a.isLoopback)) {
    final known = [
      for (final a in addresses)
        if (!a.isLoopback) a.address,
    ];
    _fail('--advertise $value bu bilgisayarın adreslerinden biri değil '
        '(${known.join(', ')})');
  }
  return value;
}

int _port(ArgResults cmd, String name) {
  final p = int.tryParse(cmd.option(name)!);
  if (p == null || p < 0 || p > 65535) _fail('geçersiz port: --$name');
  return p;
}

String _ask(String prompt) {
  stdout.write('$prompt: ');
  final line = stdin.readLineSync(encoding: utf8);
  if (line == null) _fail('girdi kesildi');
  return line.trim();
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

String _askNew(String prompt) {
  final first = _askSecret(prompt);
  final second = _askSecret('$prompt (tekrar)');
  if (first != second) _fail('girdiler eşleşmedi');
  return first;
}
