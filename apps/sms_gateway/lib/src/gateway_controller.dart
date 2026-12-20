/// Uygulama durumu: eşleşme, döngü, sayaçlar, dil.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lumen_core/lumen_core.dart';

import 'gateway_engine.dart';
import 'hub/gateway_client.dart';
import 'hub/gateway_pairing.dart';
import 'sms/sms_sender.dart';
import 'storage/gateway_store.dart';

/// Kuyruk sorgu aralığı (ADR-041).
const pollInterval = Duration(seconds: 15);

typedef PairFn = Future<GatewayConfig> Function(GatewayPairingCode code);

class GatewayController extends ChangeNotifier {
  GatewayController({
    required this.store,
    required this.sender,
    PairFn? pair,
    this.keepAwake,
    DateTime Function()? clock,
  }) : _pair =
           pair ??
           ((code) => pairGateway(code, deviceName: 'Lumen SMS Gateway')),
       _clock = clock ?? (() => DateTime.now().toUtc());

  final GatewayStore store;
  final SmsSender sender;
  final PairFn _pair;
  final DateTime Function() _clock;

  /// Ekranı açık tut (`wakelock_plus`); testlerde verilmez.
  final Future<void> Function(bool on)? keepAwake;

  GatewayConfig? config;
  String languageCode = defaultLocale.code;
  bool hasPermission = false;
  bool pairing = false;
  PairingProblem? pairingError;
  CycleState? lastState;
  DateTime? lastCheck;
  List<SendRecord> log = [];

  Timer? _timer;
  GatewayClient? _client;
  GatewayEngine? _engine;

  int get sentCount => log.where((r) => r.sent).length;
  int get failedCount => log.where((r) => !r.sent).length;
  List<SendRecord> get recent => log.reversed.take(20).toList();

  Future<void> init() async {
    languageCode = await store.readLanguage() ?? defaultLocale.code;
    config = await store.readConfig();
    log = await store.readLog();
    hasPermission = await sender.hasPermission();
    notifyListeners();
    if (config != null) await _start();
  }

  Future<void> setLanguage(String code) async {
    languageCode = localeFor(code).code;
    await store.writeLanguage(languageCode);
    notifyListeners();
  }

  Future<void> requestPermission() async {
    hasPermission = await sender.requestPermission();
    notifyListeners();
    if (hasPermission) await runCycle();
  }

  Future<bool> pair(GatewayPairingCode code) async {
    pairing = true;
    pairingError = null;
    notifyListeners();
    try {
      final c = await _pair(code);
      await store.writeConfig(c);
      config = c;
      await store.writeLog(log = []);
      await _start();
      return true;
    } on PairingError catch (e) {
      pairingError = e.problem;
      return false;
    } finally {
      pairing = false;
      notifyListeners();
    }
  }

  void showPairingError(PairingProblem problem) {
    pairingError = problem;
    notifyListeners();
  }

  /// QR metnini çözer; geçersizse hatayı gösterir.
  Future<bool> pairFromQr(String text) async {
    try {
      return await pair(GatewayPairingCode.parse(text));
    } on PairingError catch (e) {
      showPairingError(e.problem);
      return false;
    }
  }

  Future<void> _start() async {
    _stop();
    _client = GatewayClient.fromConfig(config!);
    _engine = GatewayEngine(
      client: _client!,
      sender: sender,
      store: store,
      clock: _clock,
    );
    await keepAwake?.call(true);
    _timer = Timer.periodic(pollInterval, (_) => runCycle());
    // İlk tur beklenmez: gönderim dakikalar sürebilir, hub kapalıysa ağ zaman
    // aşımı beklenir. Eşleşme ekranı ve açılış bunu beklememeli.
    unawaited(runCycle());
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _client?.close();
    _client = null;
    _engine = null;
  }

  Future<void> runCycle() async {
    final engine = _engine;
    if (engine == null) return;
    final r = await engine.runOnce();
    lastState = r.state;
    lastCheck = _clock();
    hasPermission = r.state != CycleState.noPermission;
    log = await store.readLog();
    notifyListeners();
  }

  Future<void> unpair() async {
    _stop();
    await keepAwake?.call(false);
    await store.writeConfig(null);
    await store.writeLog(log = []);
    config = null;
    lastState = null;
    lastCheck = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }
}
