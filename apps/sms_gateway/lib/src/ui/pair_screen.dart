import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../hub/gateway_pairing.dart';
import 'app.dart';
import 'scope.dart';

String pairingErrorKey(PairingProblem p) => switch (p) {
  PairingProblem.invalidCode => SmsAiKeys.gatewayErrorInvalidCode,
  PairingProblem.unreachable => SmsAiKeys.gatewayErrorUnreachable,
  PairingProblem.fingerprintMismatch => SmsAiKeys.gatewayErrorFingerprint,
  PairingProblem.rejected => SmsAiKeys.gatewayErrorRejected,
  PairingProblem.tooManyAttempts => SmsAiKeys.gatewayErrorTooMany,
};

class PairScreen extends StatefulWidget {
  const PairScreen({super.key});

  @override
  State<PairScreen> createState() => _PairScreenState();
}

class _PairScreenState extends State<PairScreen> {
  final _address = TextEditingController();
  final _fingerprint = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    _fingerprint.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final text = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const _ScanPage()));
    if (text == null || !mounted) return;
    await GatewayScope.of(context).pairFromQr(text);
  }

  Future<void> _manual() async {
    final c = GatewayScope.of(context);
    try {
      await c.pair(
        GatewayPairingCode.manual(_address.text, _fingerprint.text, _code.text),
      );
    } on PairingError catch (e) {
      c.showPairingError(e.problem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = GatewayScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(SmsAiKeys.gatewayTitle)),
        actions: const [LanguageButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Icon(Icons.sms_outlined, size: 64),
          const SizedBox(height: 16),
          Text(
            context.t(SmsAiKeys.gatewayIntro),
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            context.t(SmsAiKeys.gatewayPairHint),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: c.pairing ? null : _scan,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(context.t(SmsAiKeys.gatewayPairScan)),
          ),
          if (c.pairing) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(
              context.t(SmsAiKeys.gatewayPairWorking),
              textAlign: TextAlign.center,
            ),
          ],
          if (c.pairingError != null) ...[
            const SizedBox(height: 16),
            Text(
              context.t(pairingErrorKey(c.pairingError!)),
              key: const Key('pairingError'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 16),
          ExpansionTile(
            // Hata satırı üstte belirince bölüm kapanmasın, değerler kalsın.
            key: const PageStorageKey('manualPairing'),
            maintainState: true,
            title: Text(context.t(SmsAiKeys.gatewayPairManual)),
            children: [
              TextField(
                controller: _address,
                decoration: InputDecoration(
                  labelText: context.t(SmsAiKeys.gatewayPairAddress),
                ),
                keyboardType: TextInputType.url,
              ),
              TextField(
                controller: _fingerprint,
                decoration: InputDecoration(
                  labelText: context.t(SmsAiKeys.gatewayPairFingerprint),
                ),
              ),
              TextField(
                controller: _code,
                decoration: InputDecoration(
                  labelText: context.t(SmsAiKeys.gatewayPairCode),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: c.pairing ? null : _manual,
                child: Text(context.t(SmsAiKeys.gatewayPairSubmit)),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScanPage extends StatefulWidget {
  const _ScanPage();

  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage> {
  final _controller = MobileScannerController();
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t(SmsAiKeys.gatewayPairScan))),
    body: MobileScanner(
      controller: _controller,
      onDetect: (capture) {
        final value = capture.barcodes.firstOrNull?.rawValue;
        if (value == null || _done) return;
        _done = true;
        Navigator.of(context).pop(value);
      },
    ),
  );
}
