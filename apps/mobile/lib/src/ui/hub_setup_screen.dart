/// "Okul kurulumu (Hub)": QR tarama veya adres + parmak izini elle girme.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../hub/hub_discovery.dart';
import '../hub/pairing.dart';
import '../i18n/i18n.dart';
import 'common.dart';

class HubSetupScreen extends StatefulWidget {
  const HubSetupScreen({super.key, this.discovery = discoverHubs});

  /// Yerel ağda hub arama; testlerde sahtesi verilir.
  final HubDiscovery discovery;

  @override
  State<HubSetupScreen> createState() => _HubSetupScreenState();
}

class _HubSetupScreenState extends State<HubSetupScreen> {
  final _address = TextEditingController();
  final _fingerprint = TextEditingController();
  bool _busy = false;
  bool _searching = false;
  List<DiscoveredHub>? _found;
  String? _error;

  @override
  void dispose() {
    _address.dispose();
    _fingerprint.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final text = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const _ScanScreen()));
    if (text == null || !mounted) return;
    try {
      await _connect(PairingCode.parse(text));
    } on PairingError catch (e) {
      setState(() => _error = pairingMessage(context, e));
    }
  }

  /// mDNS yalnızca adresi doldurur; parmak izi kullanıcıdan gelir. Ağdaki
  /// herhangi biri aynı adla yanıt verebilir (ADR-016).
  Future<void> _discover() async {
    setState(() {
      _searching = true;
      _error = null;
    });
    final found = await widget.discovery();
    if (!mounted) return;
    setState(() {
      _searching = false;
      _found = found;
      if (found.isEmpty) _error = context.t(I18nKeys.hubDiscoverNone);
    });
  }

  void _pick(DiscoveredHub hub, String address) {
    _address.text = hub.port == 8443 ? address : '$address:${hub.port}';
    setState(() => _found = null);
    showMessage(context, context.t(I18nKeys.hubDiscoverFilled));
  }

  Future<void> _manual() async {
    try {
      await _connect(PairingCode.manual(_address.text, _fingerprint.text));
    } on PairingError catch (e) {
      setState(() => _error = pairingMessage(context, e));
    }
  }

  Future<void> _connect(PairingCode code) async {
    final app = AppScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final pairing = await app.fetchPairing(code);
      if (!mounted) return;
      if (app.replacesOtherHub(pairing)) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            content: Text(c.t(I18nKeys.hubReplaceWarning)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(c.t(I18nKeys.commonCancel)),
              ),
              FilledButton(
                key: const Key('replace-confirm'),
                onPressed: () => Navigator.pop(c, true),
                child: Text(c.t(I18nKeys.commonContinue)),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
      }
      app.commitPairing(pairing);
      showMessage(
        context,
        context.t(I18nKeys.hubPaired, {'school': pairing.schoolName}),
      );
      Navigator.of(context).pop();
    } on PairingError catch (e) {
      if (mounted) setState(() => _error = pairingMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pairing = AppScope.of(context).pairing;
    return LumenScaffold(
      title: context.t(I18nKeys.hubTitle),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (pairing != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.verified_outlined),
                title: Text(
                  context.t(I18nKeys.hubPaired, {'school': pairing.schoolName}),
                ),
                subtitle: Text(pairing.url.host),
              ),
            ),
          const SizedBox(height: 8),
          Text(context.t(I18nKeys.hubScanHint)),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('scan'),
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(context.t(I18nKeys.hubScanQr)),
            onPressed: _busy ? null : _scan,
          ),
          const Divider(height: 32),
          Text(
            context.t(I18nKeys.hubManual),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('discover'),
            icon: _searching
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.travel_explore),
            label: Text(context.t(I18nKeys.hubDiscover)),
            onPressed: _busy || _searching ? null : _discover,
          ),
          for (final hub in _found ?? const <DiscoveredHub>[])
            for (final address in hub.addresses)
              ListTile(
                key: Key('found-${hub.hubId}-$address'),
                leading: const Icon(Icons.dns_outlined),
                title: Text(
                  hub.schoolName.isEmpty ? hub.hubId : hub.schoolName,
                ),
                // Parmak izinin başı: kullanıcı hub ekranındakiyle karşılaştırır.
                subtitle: Text(
                  '$address · ${hub.fingerprintPrefix.toUpperCase()}…',
                  textDirection: TextDirection.ltr,
                ),
                onTap: () => _pick(hub, address),
              ),
          TextField(
            key: const Key('address'),
            controller: _address,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: context.t(I18nKeys.hubAddress),
            ),
          ),
          TextField(
            key: const Key('fingerprint'),
            controller: _fingerprint,
            autocorrect: false,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: context.t(I18nKeys.hubFingerprint),
              hintText: 'sha256:AB:CD:…',
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                _error!,
                key: const Key('error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 16),
          OutlinedButton(
            key: const Key('connect'),
            onPressed: _busy ? null : _manual,
            child: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(context.t(I18nKeys.hubConnect)),
          ),
        ],
      ),
    );
  }
}

class _ScanScreen extends StatefulWidget {
  const _ScanScreen();

  @override
  State<_ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<_ScanScreen> {
  final _controller = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(I18nKeys.hubScanQr),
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
