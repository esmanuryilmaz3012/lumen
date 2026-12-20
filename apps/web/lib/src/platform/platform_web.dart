/// Tarayıcı uygulaması: IndexedDB deposu, WebCrypto AES-GCM, fetch ve
/// service worker denetimi (ADR-030).
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../hub/web_hub_client.dart';
import '../storage/kv_store.dart';
import 'platform.dart';

const _dbName = 'lumen';
const _dbVersion = 1;
const _kvStore = 'kv';
const _keyStore = 'keys';
const _recordKeyName = 'record-key';

// ------------------------------------------------------------- IndexedDB

Future<JSAny?> _request(web.IDBRequest r) {
  final c = Completer<JSAny?>();
  r.onsuccess = ((web.Event _) => c.complete(r.result)).toJS;
  r.onerror = ((web.Event _) => c.completeError(
    StateError('IndexedDB: ${r.error?.message ?? 'bilinmeyen hata'}'),
  )).toJS;
  return c.future;
}

Future<web.IDBDatabase> _openDb() {
  final c = Completer<web.IDBDatabase>();
  final req = web.window.indexedDB.open(_dbName, _dbVersion);
  req.onupgradeneeded = ((web.Event _) {
    final db = req.result! as web.IDBDatabase;
    final names = db.objectStoreNames;
    if (!names.contains(_kvStore)) db.createObjectStore(_kvStore);
    if (!names.contains(_keyStore)) db.createObjectStore(_keyStore);
  }).toJS;
  req.onsuccess = ((web.Event _) => c.complete(
    req.result! as web.IDBDatabase,
  )).toJS;
  req.onerror = ((web.Event _) => c.completeError(
    StateError('IndexedDB açılamadı: ${req.error?.message}'),
  )).toJS;
  req.onblocked = ((web.Event _) => c.completeError(
    StateError('IndexedDB başka bir sekmede kilitli'),
  )).toJS;
  return c.future;
}

web.IDBObjectStore _objects(web.IDBDatabase db, String name, String mode) =>
    db.transaction(name.toJS, mode).objectStore(name);

class IndexedDbStore implements KeyValueStore {
  IndexedDbStore._(this._db);

  static Future<IndexedDbStore> open() async =>
      IndexedDbStore._(await _openDb());

  final web.IDBDatabase _db;

  web.IDBDatabase get database => _db;

  @override
  Future<String?> get(String key) async {
    final v = await _request(_objects(_db, _kvStore, 'readonly').get(key.toJS));
    return v.isA<JSString>() ? (v! as JSString).toDart : null;
  }

  @override
  Future<void> put(String key, String value) async {
    await _request(
      _objects(_db, _kvStore, 'readwrite').put(value.toJS, key.toJS),
    );
  }

  @override
  Future<void> delete(String key) async {
    await _request(_objects(_db, _kvStore, 'readwrite').delete(key.toJS));
  }

  @override
  Future<List<String>> keys() async {
    final v = await _request(_objects(_db, _kvStore, 'readonly').getAllKeys());
    final list = (v! as JSArray<JSAny?>).toDart;
    return [
      for (final k in list)
        if (k.isA<JSString>()) (k! as JSString).toDart,
    ];
  }
}

Future<KeyValueStore> openPersistentStore() async {
  // Tarayıcı depo alanı dolunca veriyi silmesin diye kalıcılık istenir;
  // reddedilirse de çalışılır.
  try {
    await web.window.navigator.storage.persist().toDart;
  } on Object {
    // Kalıcılık izni zorunlu değil.
  }
  return IndexedDbStore.open();
}

// -------------------------------------------------------------- WebCrypto

/// WebCrypto parametre sözlükleri (package:web bunları tanımlamıyor).
extension type _AesKeyGenParams._(JSObject _) implements JSObject {
  external factory _AesKeyGenParams({String name, int length});
}

extension type _AesGcmParams._(JSObject _) implements JSObject {
  external factory _AesGcmParams({
    String name,
    JSUint8Array iv,
    JSUint8Array additionalData,
  });
}

/// AES-256-GCM, anahtar **dışa aktarılamaz** `CryptoKey` olarak IndexedDB'de.
/// Sayfadaki kod bile anahtarın baytlarını okuyamaz; yalnızca kullanabilir.
class WebCryptoCipher implements RecordCipher {
  WebCryptoCipher._(this._key);

  final web.CryptoKey _key;
  final _random = Random.secure();

  static web.SubtleCrypto get _subtle => web.window.crypto.subtle;

  static Future<WebCryptoCipher> open(IndexedDbStore store) async {
    final db = store.database;
    final existing = await _request(
      _objects(db, _keyStore, 'readonly').get(_recordKeyName.toJS),
    );
    if (existing.isA<web.CryptoKey>()) {
      return WebCryptoCipher._(existing! as web.CryptoKey);
    }
    final generated = await _subtle
        .generateKey(
          _AesKeyGenParams(name: 'AES-GCM', length: 256),
          false,
          ['encrypt'.toJS, 'decrypt'.toJS].toJS,
        )
        .toDart;
    final key = generated! as web.CryptoKey;
    await _request(
      _objects(db, _keyStore, 'readwrite').put(key, _recordKeyName.toJS),
    );
    return WebCryptoCipher._(key);
  }

  @override
  Future<Uint8List> encrypt(Uint8List plain, Uint8List aad) async {
    final iv = Uint8List.fromList(
      List.generate(12, (_) => _random.nextInt(256)),
    );
    final out = await _subtle
        .encrypt(
          _AesGcmParams(name: 'AES-GCM', iv: iv.toJS, additionalData: aad.toJS),
          _key,
          plain.toJS,
        )
        .toDart;
    final cipher = (out! as JSArrayBuffer).toDart.asUint8List();
    return Uint8List.fromList([...iv, ...cipher]);
  }

  @override
  Future<Uint8List> decrypt(Uint8List sealed, Uint8List aad) async {
    if (sealed.length < 12 + 16) throw StateError('kayıt çok kısa');
    final iv = Uint8List.sublistView(sealed, 0, 12);
    final body = Uint8List.sublistView(sealed, 12);
    final out = await _subtle
        .decrypt(
          _AesGcmParams(name: 'AES-GCM', iv: iv.toJS, additionalData: aad.toJS),
          _key,
          body.toJS,
        )
        .toDart;
    return Uint8List.fromList((out! as JSArrayBuffer).toDart.asUint8List());
  }
}

Future<RecordCipher> openRecordCipher(KeyValueStore store) {
  if (store is! IndexedDbStore) return DartAesCipher.random();
  return WebCryptoCipher.open(store);
}

// --------------------------------------------------------- service worker

Future<OfflineStatus> checkOfflineStatus() async {
  if (!web.window.isSecureContext) return OfflineStatus.disabled;
  final nav = web.window.navigator;
  if (!nav.has('serviceWorker')) return OfflineStatus.failed;
  // Kayıt hatası flutter_bootstrap.js'te window.lumenSwError'a yazılır.
  bool registrationFailed() => web.window.has('lumenSwError');
  try {
    await nav.serviceWorker.ready.toDart.timeout(const Duration(seconds: 5));
    return nav.serviceWorker.controller == null
        ? OfflineStatus.pending
        : OfflineStatus.ready;
  } on TimeoutException {
    return registrationFailed() ? OfflineStatus.failed : OfflineStatus.pending;
  } on Object {
    return OfflineStatus.failed;
  }
}

// ------------------------------------------------------------------ fetch

const _timeout = Duration(seconds: 10);

Transport browserTransport() =>
    (method, path, {headers = const {}, body}) async {
      final h = web.Headers();
      headers.forEach((k, v) => h.append(k, v));
      final abort = web.AbortController();
      final timer = Timer(_timeout, () => abort.abort());
      try {
        final init = web.RequestInit(
          method: method,
          headers: h,
          cache: 'no-store',
          credentials: 'omit',
          signal: abort.signal,
        );
        if (body != null) init.body = body.toJS;
        final res = await web.window.fetch(path.toJS, init).toDart;
        final text = (await res.text().toDart).toDart;
        return TransportResponse(res.status, text);
      } on Object catch (e) {
        throw HubUnreachable(e);
      } finally {
        timer.cancel();
      }
    };

// ------------------------------------------------------------- dil tercihi

const _langKey = 'lumen.lang';

String? loadLanguagePreference() => web.window.localStorage.getItem(_langKey);

void saveLanguagePreference(String code) =>
    web.window.localStorage.setItem(_langKey, code);

// ------------------------------------------------------------ dosya işleri

/// Ağır `.lumen` şifrelemesini yapan işçi (`worker/lumen_kdf_worker.dart`,
/// `tool/build.dart` derler). Argon2id (64 MiB) ana iş parçacığını dondurmaz.
const _workerUrl = 'lumen_kdf_worker.js';

FileIo browserFiles() => _BrowserFiles();

class _BrowserFiles implements FileIo {
  @override
  Future<PickedFile?> pick(String accept) {
    final c = Completer<PickedFile?>();
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = accept;
    input.onchange = ((web.Event _) {
      final f = input.files?.item(0);
      if (f == null) {
        if (!c.isCompleted) c.complete(null);
        return;
      }
      unawaited(
        f.arrayBuffer().toDart.then(
          (buf) {
            if (!c.isCompleted) {
              c.complete(PickedFile(f.name, buf.toDart.asUint8List()));
            }
          },
          onError: (Object e) {
            if (!c.isCompleted) c.completeError(e);
          },
        ),
      );
    }).toJS;
    // Vazgeçilirse `cancel` gelir (Chrome 113+, Firefox 91+).
    input.addEventListener(
      'cancel',
      ((web.Event _) {
        if (!c.isCompleted) c.complete(null);
      }).toJS,
    );
    input.click();
    return c.future;
  }

  @override
  void save(String name, List<int> bytes, String mimeType) {
    final blob = web.Blob(
      [Uint8List.fromList(bytes).toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    final url = web.URL.createObjectURL(blob);
    final a = web.HTMLAnchorElement()
      ..href = url
      ..download = name;
    web.document.body!.append(a);
    a.click();
    a.remove();
    // İndirme başladıktan sonra bellek bırakılır.
    Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  }

  @override
  Future<void> printHtml(String html) async {
    // Görünmez çerçeve: açılır pencere engelleyicisine takılmaz. `srcdoc`
    // aynı kökendir ve hub'ın CSP'sine (frame-src 'self') uyar; blob adresi
    // engellenir. Ağ gerekmez.
    final frame = web.HTMLIFrameElement()
      ..style.position = 'fixed'
      ..style.width = '0'
      ..style.height = '0'
      ..style.border = '0';
    final loaded = Completer<void>();
    frame.onload = ((web.Event _) {
      if (!loaded.isCompleted) loaded.complete();
    }).toJS;
    frame.srcdoc = html.toJS;
    web.document.body!.append(frame);
    await loaded.future;
    // Yazı tipleri yüklensin; yoksa Arapça yedek yazı tipiyle basılır.
    final doc = frame.contentDocument;
    if (doc != null) await doc.fonts.ready.toDart;
    frame.contentWindow?.focus();
    frame.contentWindow?.print();
    // Yazdırma penceresi kapandıktan sonra çerçeve kalkar.
    Timer(const Duration(minutes: 1), () => frame.remove());
  }

  @override
  Future<List<int>> encodeLumen(List<int> transfer, String password) =>
      _runWorker('encode', transfer, password);

  @override
  Future<List<int>> decodeLumen(List<int> file, String password) =>
      _runWorker('decode', file, password);

  Future<List<int>> _runWorker(String op, List<int> data, String password) {
    final c = Completer<List<int>>();
    final web.Worker worker;
    try {
      worker = web.Worker(_workerUrl.toJS);
    } on Object {
      return Future.error(LumenCodecError('worker'));
    }
    void finish(void Function() f) {
      worker.terminate();
      if (!c.isCompleted) f();
    }

    worker.onmessage = ((web.MessageEvent e) {
      final r = e.data! as JSObject;
      final ok = (r['ok']! as JSBoolean).toDart;
      if (ok) {
        final bytes = (r['data']! as JSUint8Array).toDart;
        finish(() => c.complete(Uint8List.fromList(bytes)));
      } else {
        final reason = (r['error']! as JSString).toDart;
        finish(() => c.completeError(LumenCodecError(reason)));
      }
    }).toJS;
    worker.onerror = ((web.Event _) {
      finish(() => c.completeError(LumenCodecError('worker')));
    }).toJS;
    final msg = JSObject()
      ..['op'] = op.toJS
      ..['password'] = password.toJS
      ..['data'] = Uint8List.fromList(data).toJS;
    worker.postMessage(msg);
    return c.future;
  }
}
