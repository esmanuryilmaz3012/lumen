/// Tarayıcıya özgü parçalar (IndexedDB, WebCrypto, fetch, service worker).
/// Testler Dart VM'de koştuğu için yerlerine saplama (stub) gelir.
library;

export 'files.dart';
export 'platform_stub.dart' if (dart.library.js_interop) 'platform_web.dart';

/// Çevrimdışı modun durumu (ADR-009, ADR-030).
enum OfflineStatus {
  /// Service worker etkin; uygulama hub kapalıyken de açılır.
  ready,

  /// Service worker kaydı sürüyor (ilk açılış).
  pending,

  /// Güvenli bağlantı (HTTPS) yok: çevrimdışı mod kapalı.
  disabled,

  /// Bağlantı güvenli ama tarayıcı service worker'ı kuramadı (desteklemiyor,
  /// gizli pencere, kurum ilkesi…).
  failed,
}
