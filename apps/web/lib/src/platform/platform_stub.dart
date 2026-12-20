/// Tarayıcı dışı (Dart VM testleri) saplamalar.
library;

import '../hub/web_hub_client.dart';
import '../storage/kv_store.dart';
import 'platform.dart';

Future<KeyValueStore> openPersistentStore() async => MemoryStore();

Future<RecordCipher> openRecordCipher(KeyValueStore store) =>
    DartAesCipher.random();

Future<OfflineStatus> checkOfflineStatus() async => OfflineStatus.disabled;

Transport browserTransport() =>
    (method, path, {headers = const {}, body}) async =>
        throw HubUnreachable(UnsupportedError('tarayıcı dışında fetch yok'));

/// Dil tercihi (şifresiz, kişisel veri değil).
String? loadLanguagePreference() => null;
void saveLanguagePreference(String code) {}

/// Tarayıcı dışında dosya işleri bellekte.
FileIo browserFiles() => MemoryFiles();
