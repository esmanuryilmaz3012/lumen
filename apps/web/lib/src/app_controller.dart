/// Uygulama durumu: dil, açık oturum, hub ve çevrimdışı mod durumu.
/// `ChangeNotifier` + `Navigator` (mobil ile aynı yaklaşım, ADR-015).
library;

import 'package:flutter/foundation.dart';
import 'package:lumen_core/lumen_core.dart';

import 'auth/web_access.dart';
import 'platform/platform.dart';
import 'storage/local_data.dart';

class AppController extends ChangeNotifier {
  AppController({
    required this.access,
    this.offlineStatus = OfflineStatus.disabled,
    String? languageCode,
    this.onLanguageSaved,
    FileIo? files,
  }) : _languageCode = localeFor(languageCode).code,
       files = files ?? browserFiles();

  final WebAccess access;

  /// Dosya seçme, indirme, yazdırma ve `.lumen` şifrelemesi.
  final FileIo files;

  /// Dil seçimi tarayıcıda saklanır (şifresiz; kişisel veri değil).
  final void Function(String code)? onLanguageSaved;

  LocalData get data => access.data;

  OfflineStatus offlineStatus;

  String _languageCode;
  String get languageCode => _languageCode;
  bool get isRtl => localeFor(_languageCode).isRtl;

  /// Genel dil düğmesi (ADR-012): anında uygulanır ve tarayıcıda saklanır.
  void setLanguage(String code) {
    _languageCode = localeFor(code).code;
    onLanguageSaved?.call(_languageCode);
    notifyListeners();
  }

  ActiveSession? _session;
  ActiveSession? get session => _session;

  void openSession(ActiveSession s) {
    _session = s;
    notifyListeners();
  }

  void signOut() {
    _session = null;
    notifyListeners();
  }

  /// `null`: henüz denenmedi.
  bool? hubReachable;

  /// Yalnızca durum değişince bildirir: düzenli denetim açık ekranları
  /// (ör. kaydedilmemiş yoklama) yeniden kurmasın.
  Future<void> checkHub() async {
    bool reachable;
    try {
      await access.client.health();
      reachable = true;
    } on Object {
      reachable = false;
    }
    if (reachable == hubReachable) return;
    hubReachable = reachable;
    notifyListeners();
  }

  void setOfflineStatus(OfflineStatus s) {
    offlineStatus = s;
    notifyListeners();
  }

  /// Hub ile eşitler. Açık oturumun hesabı silindiyse oturum kapanır.
  Future<SyncReport> sync() async {
    try {
      final report = await access.sync();
      hubReachable = true;
      final s = _session;
      if (s != null) {
        final fresh = data.account(s.account.id);
        _session = fresh == null
            ? null
            : ActiveSession(fresh, access.tokenState(fresh));
      }
      return report;
    } on SignInError catch (e) {
      if (e.problem == SignInProblem.unreachable) hubReachable = false;
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  /// Olay yazıldıktan sonra tablolar yenilensin.
  void dataChanged() => notifyListeners();
}
