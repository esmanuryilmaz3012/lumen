/// Sınıf içeriği: ödev ve ders notu (§14.6). Ders notunda isteğe bağlı bir
/// YouTube linki olabilir; yalnızca YouTube adresleri kabul edilir (ADR-018).
library;

import '../events/event.dart';
import '../events/event_log.dart';

const _youtubeHosts = {'youtube.com', 'www.youtube.com', 'm.youtube.com'};
final _videoId = RegExp(r'^[A-Za-z0-9_-]{6,20}$');

/// [url] bir YouTube video/oynatma listesi adresi mi?
///
/// Kabul edilenler: `https://youtu.be/<id>`, `https://(www.|m.)youtube.com/`
/// `watch?v=<id>`, `shorts/<id>`, `embed/<id>`, `live/<id>`,
/// `playlist?list=<id>`. Başka site, kullanıcı adı/parola veya port içeren
/// adres reddedilir: öğrenciye beklenmedik bir sayfa açılmaz.
bool isYoutubeUrl(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null || (u.scheme != 'https' && u.scheme != 'http')) return false;
  if (u.userInfo.isNotEmpty || u.hasPort) return false;
  final host = u.host.toLowerCase();
  final segs = u.pathSegments.where((s) => s.isNotEmpty).toList();
  if (host == 'youtu.be') {
    return segs.length == 1 && _videoId.hasMatch(segs.single);
  }
  if (!_youtubeHosts.contains(host)) return false;
  if (segs.length == 1 && segs.single == 'watch') {
    return _videoId.hasMatch(u.queryParameters['v'] ?? '');
  }
  if (segs.length == 1 && segs.single == 'playlist') {
    return RegExp(r'^[A-Za-z0-9_-]{10,64}$')
        .hasMatch(u.queryParameters['list'] ?? '');
  }
  return segs.length == 2 &&
      const {'shorts', 'embed', 'live'}.contains(segs.first) &&
      _videoId.hasMatch(segs.last);
}

/// Sınıfın silinmemiş ödevleri, teslim tarihi en yakın önce.
List<Event> assignmentsOf(EventLog log) => [
      ...log.live(EventTypes.assignment),
    ]..sort((a, b) {
        final byDue = (a.data['dueDate'] as String)
            .compareTo(b.data['dueDate'] as String);
        return byDue != 0 ? byDue : a.compareOrder(b);
      });

/// Sınıfın silinmemiş ders notları, en yeni önce.
List<Event> lessonNotesOf(EventLog log) => [
      ...log.live(EventTypes.lessonNote),
    ]..sort((a, b) => b.compareOrder(a));
