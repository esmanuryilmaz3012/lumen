/// `.lumen` şifreleme işçisi (ADR-032). Ana sayfa bunu `new Worker()` ile
/// başlatır; Argon2id (64 MiB, 3 tur) burada çalıştığı için ekran donmaz.
///
/// İleti: `{op: 'encode' | 'decode', password, data: Uint8Array}`.
/// Yanıt: `{ok: true, data}` ya da `{ok: false, error}`; `error`:
/// `seal` (yanlış parola / bozuk dosya), `not_lumen`, `bad_request`.
///
/// Derleme: `dart run tool/build.dart` (`dart compile js`).
library;

import 'dart:js_interop';
import 'dart:async';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:web/web.dart' as web;

@JS('self')
external web.DedicatedWorkerGlobalScope get _self;

void main() {
  // `cryptography` paketi güvenli rastgele sayı için `window.crypto` ve
  // `window.isSecureContext` okur; işçide `window` yoktur ama aynı özellikler
  // `self` üzerindedir. Algoritmalar saf Dart'tır (Argon2id zaten Dart).
  globalContext['window'] = globalContext;
  Cryptography.instance = DartCryptography.defaultInstance;
  _self.onmessage = ((web.MessageEvent e) {
    unawaited(_handle(e));
  }).toJS;
}

Future<void> _handle(web.MessageEvent e) async {
  final reply = JSObject();
  try {
    final m = e.data! as JSObject;
    final op = (m['op']! as JSString).toDart;
    final password = (m['password']! as JSString).toDart;
    final data = (m['data']! as JSUint8Array).toDart;
    final List<int> out;
    switch (op) {
      case 'encode':
        out = await encodeLumenFile(data, password);
      case 'decode':
        if (!isLumenFile(data)) {
          reply['ok'] = false.toJS;
          reply['error'] = 'not_lumen'.toJS;
          _self.postMessage(reply);
          return;
        }
        out = await decodeLumenFile(data, password);
      default:
        throw ArgumentError(op);
    }
    reply['ok'] = true.toJS;
    reply['data'] = Uint8List.fromList(out).toJS;
  } on SealError {
    reply['ok'] = false.toJS;
    reply['error'] = 'seal'.toJS;
  } on Object catch (e) {
    reply['ok'] = false.toJS;
    reply['error'] = 'bad_request'.toJS;
    // Tanı için hata türü (parola ya da veri içermez).
    reply['detail'] = e.runtimeType.toString().toJS;
    reply['message'] = e.toString().split('\n').first.toJS;
  }
  _self.postMessage(reply);
}
