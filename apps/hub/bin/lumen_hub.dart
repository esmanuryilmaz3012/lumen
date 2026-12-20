import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:lumen_hub/hub.dart';
import 'package:lumen_hub/src/net/mdns_responder.dart';
import 'package:lumen_hub/src/pairing_qr.dart';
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
      ..addOption('advertise', help: _advertiseHelp)
      ..addFlag('mdns',
          defaultsTo: true,
          help: 'Hub\'ı yerel ağda duyur (_lumen._tcp, UDP 5353)')
      ..addOption('ai-model',
          help: 'Katman 2a yerel model adı (ör. gemma3:4b). Verilmezse '
              'yapay zeka yalnızca şablonlarla çalışır (ADR-043).')
      ..addOption('ollama-url',
          defaultsTo: 'http://127.0.0.1:11434',
          help: 'Ollama adresi; yalnızca bu bilgisayar (loopback) kabul edilir')
      ..addOption('backup-dir',
          help: 'Sürekli şifreli yedek klasörü (ör. USB bellek, ADR-044)'),
  );
  parser.addCommand(
    'backup',
    ArgParser()
      ..addOption('to', help: 'Yedek klasörü (hub kapalıyken çalıştırın)'),
  );
  parser.addCommand(
    'restore',
    ArgParser()..addOption('from', help: 'Yedek klasörü (başka bilgisayarda)'),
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
      case 'backup':
        await _backup(paths, command);
      case 'restore':
        await _restore(paths, command);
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
  backup    Tek seferlik şifreli yedek (hub kapalıyken): backup --to <klasör>
  restore   Yedeği bu bilgisayara kurar (yedek hub): restore --from <klasör>

${parser.usage}''';

/// Sunucu soketi açılamadığında okunaklı mesaj (yığın izi yerine).
String _portProblem(
  SocketException e, {
  required int httpsPort,
  required int httpPort,
}) {
  final port = e.port ?? 0;
  final which = port == httpPort ? '--http-port' : '--https-port';
  final code = e.osError?.errorCode;
  // EADDRINUSE: Linux 98, macOS 48, Windows 10048.
  final inUse = code == 98 || code == 48 || code == 10048;
  if (inUse) {
    final repair =
        which == '--https-port' ? ' (telefonlar yeniden eşleşmeli)' : '';
    return 'port $port kullanımda: başka bir hub ya da program açık olabilir. '
        'Onu kapatın ya da $which ile başka bir port verin$repair.';
  }
  return 'port $port açılamadı (${e.osError?.message ?? e.message}). '
      '$which ile başka bir port deneyin.';
}

Never _fail(String message) {
  stderr.writeln('Hata: $message');
  exit(1);
}

Future<void> _setup(HubPaths paths, ArgResults cmd) async {
  stdout.writeln('Lumen Hub kurulumu — veri klasörü: ${paths.root.path}\n');
  // Bayrakla verilen değerler hiçbir şey sorulmadan önce denetlenir.
  for (final (option, check) in [
    ('school', schoolNameProblem),
    ('admin-user', usernameProblem),
    ('admin-name', displayNameProblem),
  ]) {
    final given = cmd.option(option);
    final problem = given == null ? null : check(given);
    if (problem != null) _fail('--$option: $problem');
  }
  final school = _optionOrAsk(cmd, 'school', 'Okul adı', schoolNameProblem);
  final adminUser = _optionOrAsk(
    cmd,
    'admin-user',
    'Admin kullanıcı adı (ör. esmanur.yilmaz)',
    usernameProblem,
  );
  final adminName = _optionOrAsk(
    cmd,
    'admin-name',
    'Admin görünen adı (ör. Esmanur Yılmaz)',
    displayNameProblem,
  );
  final password = _askNew('Admin şifresi (en az 8 karakter)', passwordProblem);
  final pin = _askNew('Admin PIN (4–6 rakam)', pinProblem);
  stdout.writeln(
    '\nAnahtar deposu parolası hub her açıldığında sorulur ve hiçbir yere '
    'kaydedilmez. Unutulursa hub verisi açılamaz; güvenli bir yerde saklayın.',
  );
  final passphrase = Platform.environment[passphraseEnv] ??
      _askNew('Anahtar deposu parolası (en az 12 karakter)', passphraseProblem);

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
  final aiModel = _aiModel(cmd);
  final backupDir = cmd.option('backup-dir');
  final hub = await HubRuntime.open(
    paths,
    passphrase,
    warn: stderr.writeln,
    aiModel: aiModel,
    backupDir: backupDir == null ? null : Directory(backupDir),
  );
  // Açılışta bir yedek alınır: klasör yazılamıyorsa hemen görülür.
  await hub.backup?.flush(force: true);
  final aiStatus = await hub.ai.status();
  final httpsPort = _port(cmd, 'https-port');
  final httpPort = _port(cmd, 'http-port');
  final addresses = await hubIpAddresses();
  final advertise = _advertise(cmd, addresses);
  final HubServers servers;
  try {
    servers = await startHub(
      hub,
      address: InternetAddress(cmd.option('host')!),
      httpsPort: httpsPort,
      httpPort: httpPort,
      certificateAddresses: addresses,
    );
  } on SocketException catch (e) {
    await hub.close();
    _fail(_portProblem(e, httpsPort: httpsPort, httpPort: httpPort));
  }
  final pairing = hub.info.pairingPayload(
    addresses: addresses,
    httpsPort: servers.https.port,
    httpPort: servers.http.port,
    advertise: advertise,
  );
  final mdns = cmd.flag('mdns')
      ? await MdnsResponder.start(
          LumenService.forHub(
            hub.info,
            port: servers.https.port,
            addresses: addresses,
          ),
          warn: stderr.writeln,
        )
      : null;
  stdout
    ..writeln(renderQr(pairingQrData(pairing)))
    ..writeln(
        'Cihaz eşleşmesi: Lumen uygulamasında "Okul kurulumu (Hub)" → QR kodu tara.')
    ..writeln()
    ..writeln('Lumen Hub çalışıyor — ${hub.info.schoolName}')
    ..writeln('  API (HTTPS):        ${pairing['url']}/api/v1/')
    ..writeln(
        '  CA indirme (HTTP):  ${(pairing['caUrl']! as String).replaceFirst('/ca.pem', '/')}')
    ..writeln('  CA parmak izi:      ${hub.info.caFingerprint}')
    ..writeln(mdns == null
        ? '  Yerel ağ duyurusu:  kapalı'
        : '  Yerel ağ duyurusu:  ${mdns.service.instance}')
    ..writeln(switch (aiStatus) {
      {'enabled': false} => '  Yapay zeka:         şablonlar (Katman 1)',
      {'available': true} =>
        '  Yapay zeka:         şablonlar + yerel model ${aiModel!.name}',
      _ => '  Yapay zeka:         şablonlar; yerel model ${aiModel!.name} '
          'bulunamadı (Ollama çalışıyor mu? scripts/download-model)',
    })
    ..writeln(hub.backup == null
        ? '  Yedek:              kapalı (--backup-dir verin; hub bozulursa '
            'veri yalnızca cihazlardan geri toplanabilir)'
        : '  Yedek:              ${hub.backup!.target.path} (her değişiklikten '
            '30 sn sonra)')
    ..writeln(
        'SMS gateway eşleştirmek için buraya "gateway" yazıp Enter\'a basın.')
    ..writeln('Durdurmak için Ctrl+C.');
  if (hub.service.activeRecovery != null) {
    stdout.writeln('Kurtarma dönemi açık: öğretmen cihazları eşitlendikçe '
        'yedekten sonraki veri geri toplanır (ADR-044).');
  }

  // Hub konsolu: komutlar yalnızca okul bilgisayarının önündeki kişiden gelir.
  final console =
      stdin.transform(utf8.decoder).transform(const LineSplitter()).listen(
            (line) => _consoleCommand(hub, pairing, line),
            onError: (Object _) {},
            cancelOnError: true,
          );

  final done = Completer<void>();
  void stop(ProcessSignal _) {
    if (!done.isCompleted) done.complete();
  }

  ProcessSignal.sigint.watch().listen(stop);
  if (!Platform.isWindows) ProcessSignal.sigterm.watch().listen(stop);
  await done.future;
  stdout.writeln('Kapatılıyor…');
  await console.cancel();
  await mdns?.close();
  await servers.close();
  await hub.close();
  exit(0);
}

/// `--ai-model` verilmezse `null`: Katman 2a kapalı.
LocalModel? _aiModel(ArgResults cmd) {
  final name = cmd.option('ai-model');
  if (name == null || name.trim().isEmpty) return null;
  final url = Uri.tryParse(cmd.option('ollama-url')!);
  if (url == null || !OllamaModel.isLoopbackUrl(url)) {
    throw HubSetupError(
        '--ollama-url bu bilgisayarı göstermeli (127.0.0.1, ::1 veya localhost)');
  }
  return OllamaModel(name: name.trim(), baseUrl: url);
}

Future<void> _backup(HubPaths paths, ArgResults cmd) async {
  final to = cmd.option('to');
  if (to == null || to.isEmpty) _fail('--to <klasör> gerekli');
  final passphrase = Platform.environment[passphraseEnv] ??
      _askSecret('Anahtar deposu parolası');
  final m = await backupHub(
    paths: paths,
    passphrase: passphrase,
    target: Directory(to),
  );
  stdout
    ..writeln('Yedek yazıldı: $to/$backupDirName')
    ..writeln('  Okul: ${m.schoolName}, ${m.files.length} dosya, '
        '${m.createdAt.toLocal()}')
    ..writeln('Yedek şifrelidir; açmak için hub parolası gerekir.');
}

Future<void> _restore(HubPaths paths, ArgResults cmd) async {
  final from = cmd.option('from');
  if (from == null || from.isEmpty) _fail('--from <klasör> gerekli');
  stdout.writeln('Yedek doğrulanıyor ve kuruluyor — veri klasörü: '
      '${paths.root.path}');
  final passphrase = Platform.environment[passphraseEnv] ??
      _askSecret('Anahtar deposu parolası (eski hub\'ın parolası)');
  final r = await restoreHub(
    from: Directory(from),
    paths: paths,
    passphrase: passphrase,
  );
  stdout
    ..writeln('\nYedek hub hazır — ${r.manifest.schoolName}')
    ..writeln('  Yedek tarihi: ${r.manifest.createdAt.toLocal()}')
    ..writeln('  Kurtarma dönemi açıldı (30 gün): öğretmen cihazları '
        'eşitlendikçe yedekten sonraki olaylar ve roster geri toplanır.')
    ..writeln('  Cihazlar yeniden eşleşmez; yeni adres mDNS ile bulunur, '
        'olmazsa "lumen_hub pairing" QR\'ını okutun.')
    ..writeln('\nÖNEMLİ: Eski hub bilgisayarını bir daha açmayın; iki hub '
        'aynı kimlikle çalışmamalı.')
    ..writeln('\nBaşlatmak için: lumen_hub serve --backup-dir <yedek klasörü>');
}

void _consoleCommand(
  HubRuntime hub,
  Map<String, Object?> pairing,
  String line,
) {
  switch (line.trim().toLowerCase()) {
    case '':
      return;
    case 'gateway':
      final code = hub.sms.issuePairingCode();
      final payload = {
        ...pairing,
        'kind': 'gateway',
        'code': code.code,
      };
      final local = code.expiresAt.toLocal();
      final hh = local.hour.toString().padLeft(2, '0');
      final mm = local.minute.toString().padLeft(2, '0');
      stdout
        ..writeln(renderQr(pairingQrData(payload)))
        ..writeln('SMS gateway eşleşmesi: gateway telefonunda Lumen SMS '
            'Gateway uygulamasıyla bu QR\'ı okutun.')
        ..writeln('QR okunamazsa "Elle gir" bölümüne şunları yazın:')
        ..writeln(
            '  Adres:      ${Uri.parse(pairing['url']! as String).authority}')
        ..writeln('  Parmak izi: ${pairing['caFingerprint']}')
        ..writeln('  Kod:        ${code.code}  (tek kullanımlık)')
        ..writeln('  Geçerlilik: $hh:$mm\'e kadar')
        ..writeln('Yeni kod istemek önceki kodu geçersiz kılar.');
    default:
      stdout.writeln('Bilinmeyen komut. Kullanılabilir: gateway');
  }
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
  stdout
    ..writeln(renderQr(pairingQrData(payload)))
    ..writeln(const JsonEncoder.withIndent('  ').convert(payload));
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

typedef _Check = String? Function(String value);

/// Bayrakla verilmediyse sorar (bayraklar `_setup` başında denetlenir).
String _optionOrAsk(
    ArgResults cmd, String option, String prompt, _Check check) {
  final given = cmd.option(option);
  return given == null ? _askValid(prompt, check) : given.trim();
}

/// Girdiyi yazıldığı anda denetler; hatalıysa nedenini söyleyip yeniden sorar.
/// Terminal yoksa (betik/CI) yeniden sormak sonsuz döngü olur, hemen durur.
String _askValid(String prompt, _Check check) {
  while (true) {
    final value = _ask(prompt);
    final problem = check(value);
    if (problem == null) return value;
    _retryOrFail(problem);
  }
}

void _retryOrFail(String problem) {
  if (!stdin.hasTerminal) _fail(problem);
  stderr.writeln('  ✗ $problem — tekrar deneyin.');
}

String? _readLine() {
  try {
    return stdin.readLineSync(encoding: utf8);
  } on StdinException {
    _fail('girdi okunamadı; komutu bir terminalde çalıştırın');
  }
}

String _ask(String prompt) {
  stdout.write('$prompt: ');
  final line = _readLine();
  if (line == null) _fail('girdi kesildi');
  return line.trim();
}

String _askSecret(String prompt) {
  stdout.write('$prompt: ');
  final interactive = stdin.hasTerminal;
  if (interactive) stdin.echoMode = false;
  try {
    final line = _readLine();
    if (line == null) _fail('girdi kesildi');
    return line;
  } finally {
    if (interactive) {
      stdin.echoMode = true;
      stdout.writeln();
    }
  }
}

/// Gizli girdiyi iki kez ister; kurala uymuyorsa veya eşleşmiyorsa yeniden sorar.
String _askNew(String prompt, _Check check) {
  while (true) {
    final first = _askSecret(prompt);
    final problem = check(first);
    if (problem != null) {
      _retryOrFail(problem);
      continue;
    }
    if (_askSecret('$prompt (tekrar)') == first) return first;
    _retryOrFail('girdiler eşleşmedi');
  }
}
