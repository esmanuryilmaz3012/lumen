/// Davet kodu kaba kuvvetine karşı sınırlayıcı (ADR-007).
///
/// 6 haneli kodun 1 000 000 olasılığı var; çevrim içi tahmin ancak toplam
/// deneme sayısı küçük tutulursa önlenir. Sınırlar:
/// - IP başına 5 hatalı deneme → 5 dakika kilit (IP değiştirmek kolay olduğu
///   için tek başına yetmez),
/// - **tüm hub için 24 saatte en fazla 50 hatalı deneme.** Dolunca aktivasyon
///   kapanır ve hub konsola uyarı yazar.
/// En kötü durumda haftada ≈ 350 tahmin: 50 aktif davette başarı olasılığı
/// ≈ %1,75. Dakika başına sınır (ör. 30/dk) haftada ≈ 300 000 tahmine izin
/// verirdi ve aktif bir kodu neredeyse kesin bulurdu (ADR-007).
/// Sayaçlar bellektedir; hub yeniden başlayınca sıfırlanır. Hub açılışı
/// parola gerektirdiği için bunu saldırgan tetikleyemez.
library;

import '../hub_service.dart' show HubError;

const activationFailuresPerIp = 5;
const activationIpLockout = Duration(minutes: 5);
const activationGlobalFailuresPerDay = 50;
const _globalWindow = Duration(hours: 24);

class ActivationLimiter {
  ActivationLimiter({DateTime Function()? clock, this.onGlobalLimit})
      : _clock = clock ?? (() => DateTime.now().toUtc());

  final DateTime Function() _clock;

  /// Hub genel bütçesi dolduğunda bir kez çağrılır (konsol uyarısı).
  final void Function()? onGlobalLimit;
  final Map<String, ({int failures, DateTime? lockedUntil})> _byIp = {};
  final List<DateTime> _recentFailures = [];

  /// Deneme yapılabilir mi? Değilse 429 `too_many_attempts`.
  void check(String ip) {
    final now = _clock();
    _prune(now);
    final locked = _byIp[ip]?.lockedUntil;
    if (locked != null && now.isBefore(locked)) {
      throw HubError(
        429,
        'too_many_attempts',
        'çok fazla hatalı deneme; ${locked.difference(now).inMinutes + 1} dakika sonra deneyin',
      );
    }
    if (_recentFailures.length >= activationGlobalFailuresPerDay) {
      throw HubError(
        429,
        'too_many_attempts',
        'çok fazla hatalı deneme; aktivasyon geçici olarak kapalı, '
            'öğretmeninize başvurun',
      );
    }
  }

  void fail(String ip) {
    final now = _clock();
    _recentFailures.add(now);
    if (_recentFailures.length == activationGlobalFailuresPerDay) {
      onGlobalLimit?.call();
    }
    final failures = (_byIp[ip]?.failures ?? 0) + 1;
    _byIp[ip] = failures >= activationFailuresPerIp
        ? (failures: 0, lockedUntil: now.add(activationIpLockout))
        : (failures: failures, lockedUntil: null);
  }

  void succeed(String ip) => _byIp.remove(ip);

  void _prune(DateTime now) {
    final windowStart = now.subtract(_globalWindow);
    _recentFailures.removeWhere((t) => !t.isAfter(windowStart));
    _byIp.removeWhere(
      (_, v) =>
          v.failures == 0 &&
          (v.lockedUntil == null || !now.isBefore(v.lockedUntil!)),
    );
  }
}
