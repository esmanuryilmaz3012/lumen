/// Hub olay deposu: sınıf başına şifreli, salt-eklemeli, hash zincirli dosya (ADR-013).
///
/// Satır biçimi: `{"seq": n, "prev": "<önceki satırın SHA-256'sı>", "data": "<base64>"}`
/// - `data`: olayın kanonik JSON'u, veri anahtarıyla AES-256-GCM şifreli.
/// - AAD = sınıf id + seq + prev: bir satırı başka yere taşımak veya zinciri
///   değiştirmek şifre çözmeyi bozar.
/// - `prev` zinciri: aradan satır silmek veya araya eklemek tespit edilir.
/// - `.head` dosyası son satırın sıra no + özetini şifreli tutar: sondan satır
///   silmek (kısaltma) da tespit edilir.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:meta/meta.dart';
import 'package:pointycastle/export.dart' show SHA256Digest;

import '../crypto/keystore.dart' show writeAtomic;
import '../crypto/sealed.dart' as sealed;

/// Depo bütünlüğü bozulmuş: hub bu durumda açılmaz.
class LogIntegrityError implements Exception {
  LogIntegrityError(this.message);

  final String message;

  @override
  String toString() => 'LogIntegrityError: $message';
}

/// Sunucunun geliş sırasıyla saklanan olay.
@immutable
class StoredEvent {
  const StoredEvent(this.seq, this.event);

  final int seq;
  final Event event;

  Map<String, Object?> toJson() => {'seq': seq, 'event': event.toJson()};
}

enum AppendOutcome { added, duplicate }

const _genesis =
    '0000000000000000000000000000000000000000000000000000000000000000';

String _sha256Hex(String line) => [
      for (final b
          in SHA256Digest().process(Uint8List.fromList(utf8.encode(line))))
        b.toRadixString(16).padLeft(2, '0'),
    ].join();

class EncryptedEventStore {
  EncryptedEventStore._(this.classId, this._file, this._headFile, this._key);

  /// Depoyu açar (yoksa oluşturur) ve tüm olayları doğrulayarak belleğe yükler.
  static Future<EncryptedEventStore> open(
    Directory dir,
    String classId,
    SecretKey key,
  ) async {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(classId)) {
      throw ArgumentError.value(classId, 'classId', 'geçersiz karakter');
    }
    await dir.create(recursive: true);
    final store = EncryptedEventStore._(
      classId,
      File('${dir.path}${Platform.pathSeparator}$classId.log'),
      File('${dir.path}${Platform.pathSeparator}$classId.head'),
      key,
    );
    await store._load();
    return store;
  }

  final String classId;
  final File _file;
  final File _headFile;
  final SecretKey _key;

  final EventLog log = EventLog();
  final List<StoredEvent> _records = [];
  String _lastHash = _genesis;
  Future<void> _tail = Future.value();

  /// Her yeni olaydan sonra çağrılır (sürekli yedek, ADR-044).
  void Function()? onWrite;

  /// Günlüğü ve `.head`'i, yazma kuyruğunda bekleyerek tutarlı biçimde
  /// [dir] içine kopyalar.
  Future<void> snapshotTo(Directory dir) {
    final result = _tail.then((_) async {
      final sep = Platform.pathSeparator;
      if (_file.existsSync()) await _file.copy('${dir.path}$sep$classId.log');
      await _headFile.copy('${dir.path}$sep$classId.head');
    });
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  int get lastSeq => _records.length;

  /// [seq]'ten sonra gelen olaylar (sunucuya geliş sırasıyla).
  List<StoredEvent> since(int seq) =>
      seq >= _records.length ? const [] : _records.sublist(seq < 0 ? 0 : seq);

  List<int> _aad(int seq, String prev) => utf8.encode('$classId|$seq|$prev');
  List<int> get _headAad => utf8.encode('head|$classId');

  Future<void> _load() async {
    final head = await _readHead();
    if (!_file.existsSync()) {
      if (head != null && head.seq > 0) {
        throw LogIntegrityError('$classId: günlük dosyası silinmiş');
      }
      await _writeHead();
      return;
    }

    final lines = (await _file.readAsString())
        .split('\n')
        .where((l) => l.isNotEmpty)
        .toList();
    if (head == null && lines.isNotEmpty) {
      throw LogIntegrityError('$classId: .head dosyası eksik');
    }
    final headSeq = head?.seq ?? 0;

    for (var i = 0; i < lines.length; i++) {
      final seq = i + 1;
      try {
        await _verifyAndApply(lines[i], seq);
      } on LogIntegrityError {
        // Son satır, .head'e yazılmadan önce yarım kalmış olabilir (elektrik kesintisi).
        if (i == lines.length - 1 && seq > headSeq) {
          await _rewrite(lines.sublist(0, i));
          break;
        }
        rethrow;
      }
    }

    if (lastSeq < headSeq) {
      throw LogIntegrityError(
        '$classId: günlük kısaltılmış ($lastSeq < $headSeq)',
      );
    }
    if (head != null && headSeq > 0) {
      final hashAtHead = _sha256Hex(lines[headSeq - 1]);
      if (hashAtHead != head.hash) {
        throw LogIntegrityError('$classId: .head ile günlük uyuşmuyor');
      }
    }
    if (lastSeq != headSeq) await _writeHead();
  }

  Future<void> _verifyAndApply(String line, int seq) async {
    final Map<String, Object?> json;
    try {
      json = jsonDecode(line) as Map<String, Object?>;
    } on FormatException {
      throw LogIntegrityError('$classId: $seq. satır okunamadı');
    }
    if (json['seq'] != seq) {
      throw LogIntegrityError('$classId: sıra bozuk (beklenen $seq)');
    }
    final prev = json['prev'] as String?;
    if (prev != _lastHash) {
      throw LogIntegrityError('$classId: $seq. satırda zincir kopuk');
    }
    final Event event;
    try {
      final clear = await sealed.openJson(
        _key,
        base64.decode(json['data'] as String),
        aad: _aad(seq, prev!),
      );
      event = Event.fromJson(clear! as Map<String, Object?>);
    } on SecretBoxAuthenticationError {
      throw LogIntegrityError('$classId: $seq. satır değiştirilmiş');
    } on FormatException {
      throw LogIntegrityError('$classId: $seq. satır çözülemedi');
    }
    try {
      log.add(event);
    } on EventConflictError {
      throw LogIntegrityError('$classId: $seq. satırda çakışan olay');
    }
    _records.add(StoredEvent(seq, event));
    _lastHash = _sha256Hex(line);
  }

  /// Olayı ekler. Aynı olay zaten varsa yazmaz; aynı id farklı içerikse
  /// [EventConflictError] fırlatır.
  Future<AppendOutcome> append(Event event) {
    final result = _tail.then((_) => _appendLocked(event));
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<AppendOutcome> _appendLocked(Event event) async {
    final existing = log[event.id];
    if (existing != null) {
      if (existing.canonical != event.canonical) {
        throw EventConflictError(existing, event);
      }
      return AppendOutcome.duplicate;
    }
    final seq = lastSeq + 1;
    final data = await sealed.sealJson(
      _key,
      event.toJson(),
      aad: _aad(seq, _lastHash),
    );
    final line = jsonEncode({
      'seq': seq,
      'prev': _lastHash,
      'data': base64.encode(data),
    });
    final raf = await _file.open(mode: FileMode.append);
    try {
      await raf.writeString('$line\n');
      await raf.flush();
    } finally {
      await raf.close();
    }
    log.add(event);
    _records.add(StoredEvent(seq, event));
    _lastHash = _sha256Hex(line);
    await _writeHead();
    onWrite?.call();
    return AppendOutcome.added;
  }

  Future<({int seq, String hash})?> _readHead() async {
    if (!_headFile.existsSync()) return null;
    try {
      final json = await sealed.openJson(
        _key,
        await _headFile.readAsBytes(),
        aad: _headAad,
      ) as Map<String, Object?>;
      return (seq: json['seq'] as int, hash: json['hash'] as String);
    } on SecretBoxAuthenticationError {
      throw LogIntegrityError('$classId: .head dosyası değiştirilmiş');
    }
  }

  Future<void> _writeHead() async {
    final data = await sealed.sealJson(
        _key,
        {
          'seq': lastSeq,
          'hash': _lastHash,
        },
        aad: _headAad);
    await writeAtomic(_headFile, data);
  }

  Future<void> _rewrite(List<String> lines) async {
    await writeAtomic(
      _file,
      utf8.encode(lines.isEmpty ? '' : '${lines.join('\n')}\n'),
    );
  }
}
