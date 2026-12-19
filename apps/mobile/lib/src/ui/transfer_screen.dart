/// "Hub olmadan eşitle" (§2.2, ADR-016): QR ile al, QR ile gönder, dosyaya
/// aktar, dosyadan al. Yalnızca öğretmen oturumunda açılır.
library;

import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr/qr.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../i18n/i18n.dart';
import '../storage/local_store.dart';
import '../sync/transfer_service.dart';
import 'common.dart';
import 'home_screen.dart' show NetworkStatus, latinDigits;

/// Hata → kullanıcı mesajı.
String transferMessage(BuildContext context, Object e) => switch (e) {
  TransferError(:final problem) => context.t(switch (problem) {
    TransferProblem.invalid => I18nKeys.transferInvalid,
    TransferProblem.untrustedSender => I18nKeys.transferUntrusted,
    TransferProblem.expired => I18nKeys.transferExpired,
    TransferProblem.badSignature => I18nKeys.transferUntrusted,
    TransferProblem.senderNotTeacher => I18nKeys.transferNotTeacher,
    TransferProblem.noCommonClass => I18nKeys.transferNoCommonClass,
  }),
  TransferSetupError(:final problem) => context.t(switch (problem) {
    TransferSetupProblem.notPaired => I18nKeys.hubNotPaired,
    TransferSetupProblem.needsHubSync => I18nKeys.transferNeedsHubSync,
    TransferSetupProblem.notReceiverCode => I18nKeys.transferWrongCode,
  }),
  SealError() => context.t(I18nKeys.transferWrongPassword),
  _ => context.t(I18nKeys.transferInvalid),
};

class TransferMenuScreen extends StatelessWidget {
  const TransferMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final teacher = app.session?.account;
    if (teacher == null) return const SizedBox.shrink();
    final canSend = app.transfer.canSend(teacher);
    Widget option(
      String key,
      IconData icon,
      String title,
      String hint,
      Widget? screen,
    ) => Card(
      child: ListTile(
        key: Key(key),
        enabled: screen != null,
        leading: Icon(icon, size: 32),
        title: Text(context.t(title)),
        subtitle: Text(
          context.t(screen == null ? I18nKeys.transferNeedsHubSync : hint),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: screen == null
            ? null
            : () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => screen)),
      ),
    );
    return LumenScaffold(
      title: context.t(I18nKeys.transferTitle),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(context.t(I18nKeys.transferHint)),
          const SizedBox(height: 16),
          option(
            'qr-receive',
            Icons.qr_code_scanner,
            I18nKeys.transferQrReceive,
            I18nKeys.transferQrReceiveHint,
            const QrReceiveScreen(),
          ),
          option(
            'qr-send',
            Icons.qr_code_2,
            I18nKeys.transferQrSend,
            I18nKeys.transferQrSendHint,
            canSend ? const QrSendScreen() : null,
          ),
          option(
            'file-export',
            Icons.upload_file,
            I18nKeys.transferFileExport,
            I18nKeys.transferFileExportHint,
            canSend ? const FileExportScreen() : null,
          ),
          option(
            'file-import',
            Icons.file_open_outlined,
            I18nKeys.transferFileImport,
            I18nKeys.transferFileImportHint,
            const FileImportScreen(),
          ),
          const SizedBox(height: 16),
          const NetworkStatus(),
        ],
      ),
    );
  }
}

/// İçe aktarma önizlemesi ve onay. Onaylanırsa uygular ve sonucu gösterir.
Future<bool> confirmAndApply(
  BuildContext context,
  TransferImport imp,
  SyncPath path,
) async {
  final app = AppScope.of(context);
  final teacher = app.session?.account;
  if (teacher == null) return false;
  final rejected = imp.classes.fold(0, (n, c) => n + c.rejected.length);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        ctx.t(I18nKeys.transferSender, {'name': imp.sender.displayName}),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ctx.t(I18nKeys.transferNewRecords, {
              'count': latinDigits('${imp.newEvents}'),
            }),
            key: const Key('import-count'),
          ),
          if (rejected > 0)
            Text(
              ctx.t(I18nKeys.transferRejected, {
                'count': latinDigits('$rejected'),
              }),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(ctx.t(I18nKeys.commonCancel)),
        ),
        FilledButton(
          key: const Key('import-confirm'),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(ctx.t(I18nKeys.transferConfirm)),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  final applied = app.applyTransfer(imp, path);
  showMessage(
    context,
    context.t(I18nKeys.transferImported, {
      'count': latinDigits('${applied.added}'),
    }),
  );
  return true;
}

// -------------------------------------------------------------- QR ile al

class QrReceiveScreen extends StatefulWidget {
  const QrReceiveScreen({super.key});

  @override
  State<QrReceiveScreen> createState() => _QrReceiveScreenState();
}

class _QrReceiveScreenState extends State<QrReceiveScreen> {
  QrReceiveSession? _session;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final app = AppScope.of(context);
    try {
      final s = await app.transfer.startQrReceive(app.session!.account);
      if (mounted) setState(() => _session = s);
    } on Object catch (e) {
      if (mounted) setState(() => _error = transferMessage(context, e));
    }
  }

  Future<void> _scan() async {
    final app = AppScope.of(context);
    final bytes = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute(builder: (_) => const FrameScanScreen()),
    );
    if (bytes == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final imp = await app.transfer.openQr(
        app.session!.account,
        _session!,
        bytes,
      );
      if (!mounted) return;
      if (await confirmAndApply(context, imp, SyncPath.qr) && mounted) {
        Navigator.of(context).pop();
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = transferMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(I18nKeys.transferQrReceive),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(context.t(I18nKeys.transferShowKey)),
        const SizedBox(height: 12),
        if (_session case final s?)
          Center(child: QrView(s.code, key: const Key('receiver-qr')))
        else if (_error == null)
          const Center(child: CircularProgressIndicator()),
        if (_error != null) ErrorText(_error!),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('scan-frames'),
          icon: const Icon(Icons.qr_code_scanner),
          label: Text(context.t(I18nKeys.transferScanFrames)),
          onPressed: _session == null || _busy ? null : _scan,
        ),
      ],
    ),
  );
}

/// Kareleri okur; hepsi gelince baytları döndürür.
class FrameScanScreen extends StatefulWidget {
  const FrameScanScreen({super.key});

  @override
  State<FrameScanScreen> createState() => _FrameScanScreenState();
}

class _FrameScanScreenState extends State<FrameScanScreen> {
  final _controller = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  final _asm = QrFrameAssembler();
  bool _done = false;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    var changed = false;
    for (final b in capture.barcodes) {
      final v = b.rawValue;
      if (v != null && _asm.add(v)) changed = true;
    }
    if (!changed) return;
    if (_asm.isComplete) {
      _done = true;
      Navigator.of(context).pop(_asm.bytes);
      return;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(I18nKeys.transferScanFrames),
    body: Column(
      children: [
        Expanded(
          child: MobileScanner(controller: _controller, onDetect: _onDetect),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              LinearProgressIndicator(value: _asm.progress),
              const SizedBox(height: 8),
              Text(
                context.t(I18nKeys.transferProgress, {
                  'done': latinDigits('${_asm.received}'),
                  'total': latinDigits('${_asm.total}'),
                }),
                key: const Key('frame-progress'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// --------------------------------------------------------- QR ile gönder

class QrSendScreen extends StatefulWidget {
  const QrSendScreen({super.key});

  @override
  State<QrSendScreen> createState() => _QrSendScreenState();
}

class _QrSendScreenState extends State<QrSendScreen> {
  List<String>? _frames;
  int _index = 0;
  Timer? _timer;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scanKey());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _scanKey() async {
    final app = AppScope.of(context);
    final code = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const _KeyScanScreen()));
    if (!mounted) return;
    if (code == null) {
      Navigator.of(context).pop();
      return;
    }
    try {
      final frames = await app.transfer.qrFrames(app.session!.account, code);
      if (!mounted) return;
      await WakelockPlus.enable();
      setState(() => _frames = frames);
      // Saniyede yaklaşık 5 kare; döngü alıcı hepsini okuyana kadar sürer.
      _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (mounted) setState(() => _index = (_index + 1) % frames.length);
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = transferMessage(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final frames = _frames;
    return LumenScaffold(
      title: context.t(I18nKeys.transferQrSend),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_error != null) ErrorText(_error!),
          if (frames == null && _error == null)
            const Center(child: CircularProgressIndicator()),
          if (frames != null) ...[
            Text(context.t(I18nKeys.transferShowFrames)),
            if (frames.length > qrFrameSoftLimit)
              ErrorText(
                context.t(I18nKeys.transferTooBig, {
                  'n': latinDigits('${frames.length}'),
                }),
              ),
            const SizedBox(height: 12),
            Center(child: QrView(frames[_index], key: const Key('frame-qr'))),
            const SizedBox(height: 8),
            Center(
              child: Text(
                context.t(I18nKeys.transferFrame, {
                  'i': latinDigits('${_index + 1}'),
                  'n': latinDigits('${frames.length}'),
                }),
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('done'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.t(I18nKeys.transferDone)),
          ),
        ],
      ),
    );
  }
}

class _KeyScanScreen extends StatefulWidget {
  const _KeyScanScreen();

  @override
  State<_KeyScanScreen> createState() => _KeyScanScreenState();
}

class _KeyScanScreenState extends State<_KeyScanScreen> {
  final _controller = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(I18nKeys.transferScanKey),
    body: MobileScanner(
      controller: _controller,
      onDetect: (capture) {
        for (final b in capture.barcodes) {
          final v = b.rawValue;
          if (v == null || _done || !ReceiverKeyCode.looksLike(v)) continue;
          _done = true;
          Navigator.of(context).pop(v);
          return;
        }
      },
    ),
  );
}

// --------------------------------------------------------- dosyaya aktar

class FileExportScreen extends StatefulWidget {
  const FileExportScreen({super.key});

  @override
  State<FileExportScreen> createState() => _FileExportScreenState();
}

class _FileExportScreenState extends State<FileExportScreen> {
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final app = AppScope.of(context);
    final problem = lumenPasswordProblem(_password.text) != null
        ? context.t(I18nKeys.transferPasswordRule)
        : _password.text != _repeat.text
        ? context.t(I18nKeys.transferPasswordMismatch)
        : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bytes = await app.transfer.exportFile(
        app.session!.account,
        _password.text,
      );
      final dir = await getTemporaryDirectory();
      final stamp = formatDay(DateTime.now());
      final file = File('${dir.path}/lumen-$stamp$lumenFileExtension');
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    } on Object catch (e) {
      if (mounted) setState(() => _error = transferMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(I18nKeys.transferFileExport),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          key: const Key('password'),
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.transferPassword),
            helperText: context.t(I18nKeys.transferPasswordRule),
            helperMaxLines: 3,
          ),
        ),
        TextField(
          key: const Key('password-repeat'),
          controller: _repeat,
          obscureText: true,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.transferPasswordRepeat),
          ),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 12),
        Card(
          color: Theme.of(context).colorScheme.secondaryContainer,
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(context.t(I18nKeys.transferPasswordWarning)),
          ),
        ),
        if (_error != null) ErrorText(_error!),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('create-file'),
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.share),
          label: Text(
            context.t(
              _busy ? I18nKeys.transferWorking : I18nKeys.transferCreateFile,
            ),
          ),
          onPressed: _busy ? null : _submit,
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------- dosyadan al

class FileImportScreen extends StatefulWidget {
  const FileImportScreen({super.key, this.pickFile});

  /// Testler için: dosya seçiciyi değiştirir.
  final Future<(String, List<int>)?> Function()? pickFile;

  @override
  State<FileImportScreen> createState() => _FileImportScreenState();
}

class _FileImportScreenState extends State<FileImportScreen> {
  final _password = TextEditingController();
  (String, List<int>)? _file;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<(String, List<int>)?> _pickDefault() async {
    final f = await FilePicker.pickFile();
    if (f == null) return null;
    return (f.name, await f.readAsBytes());
  }

  Future<void> _pick() async {
    final picked = await (widget.pickFile ?? _pickDefault)();
    if (picked == null || !mounted) return;
    setState(() {
      _file = isLumenFile(picked.$2) ? picked : null;
      _error = _file == null ? context.t(I18nKeys.transferNotLumen) : null;
    });
  }

  Future<void> _open() async {
    final app = AppScope.of(context);
    final file = _file;
    if (file == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final imp = await app.transfer.openFile(
        app.session!.account,
        file.$2,
        _password.text,
      );
      if (!mounted) return;
      if (await confirmAndApply(context, imp, SyncPath.file) && mounted) {
        Navigator.of(context).pop();
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = transferMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(I18nKeys.transferFileImport),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        OutlinedButton.icon(
          key: const Key('pick-file'),
          icon: const Icon(Icons.folder_open),
          label: Text(_file?.$1 ?? context.t(I18nKeys.transferPickFile)),
          onPressed: _busy ? null : _pick,
        ),
        TextField(
          key: const Key('password'),
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.transferPassword),
          ),
          onSubmitted: (_) => _open(),
        ),
        if (_error != null) ErrorText(_error!),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('open-file'),
          onPressed: _busy || _file == null ? null : _open,
          child: Text(
            context.t(_busy ? I18nKeys.transferWorking : I18nKeys.transferOpen),
          ),
        ),
      ],
    ),
  );
}

// -------------------------------------------------------------- QR çizimi

/// QR kodu: açık zemin, koyu modüller, 4 modül sessiz bölge.
class QrView extends StatelessWidget {
  const QrView(this.data, {super.key, this.size = 300});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'QR',
    child: Container(
      color: Colors.white,
      width: size,
      height: size,
      child: CustomPaint(painter: _QrPainter(data)),
    ),
  );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.data)
    : _image = QrImage(
        QrCode(
          payload: QrPayload.fromString(data),
          errorCorrectLevel: QrErrorCorrectLevel.low,
        ),
      );

  final String data;
  final QrImage _image;

  @override
  void paint(Canvas canvas, Size size) {
    const quiet = 4;
    final n = _image.moduleCount;
    final cell = size.width / (n + 2 * quiet);
    final paint = Paint()..color = Colors.black;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (_image.isDark(r, c)) {
          canvas.drawRect(
            Rect.fromLTWH((c + quiet) * cell, (r + quiet) * cell, cell, cell),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}
