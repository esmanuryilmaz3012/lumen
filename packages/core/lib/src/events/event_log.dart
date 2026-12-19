import 'event.dart';

/// Aynı id'ye farklı içerikli iki olay geldiğinde fırlatılır.
/// Sessizce üzerine yazmak veri kaybı olurdu (ADR-003).
class EventConflictError extends Error {
  EventConflictError(this.existing, this.incoming);

  final Event existing;
  final Event incoming;

  @override
  String toString() =>
      'EventConflictError: ${existing.id} farklı içerikle iki kez geldi';
}

/// Salt-eklemeli olay günlüğü.
///
/// Birleştirme, olay id'sine göre küme birleşimidir. Bu yüzden değişmeli
/// (a∪b = b∪a), birleşmeli ve idempotenttir (a∪a = a): eşitleme hangi sırayla
/// ve kaç kez yapılırsa yapılsın sonuç aynıdır ve hiçbir olay kaybolmaz.
class EventLog {
  EventLog([Iterable<Event> events = const []]) {
    addAll(events);
  }

  final Map<String, Event> _byId = {};
  List<Event>? _sorted;

  int get length => _byId.length;

  bool contains(String id) => _byId.containsKey(id);

  Event? operator [](String id) => _byId[id];

  Set<String> get ids => _byId.keys.toSet();

  /// Olayı ekler. Yeni ise `true`, zaten varsa `false` döner.
  bool add(Event event) {
    final existing = _byId[event.id];
    if (existing != null) {
      if (existing.canonical != event.canonical) {
        throw EventConflictError(existing, event);
      }
      return false;
    }
    _byId[event.id] = event;
    _sorted = null;
    return true;
  }

  /// Olayları ekler; eklenen yeni olay sayısını döner.
  int addAll(Iterable<Event> events) {
    var added = 0;
    for (final e in events) {
      if (add(e)) added++;
    }
    return added;
  }

  /// İki günlüğün birleşimini yeni bir günlük olarak döner.
  EventLog merge(EventLog other) => EventLog(events)..addAll(other.events);

  /// Karşı tarafın bilmediği olaylar (eşitleme farkı).
  List<Event> missingFrom(Set<String> knownIds) => [
        for (final e in events)
          if (!knownIds.contains(e.id)) e,
      ];

  /// Tüm olaylar, toplam sırada (HLC, cihaz id, olay id).
  List<Event> get events =>
      _sorted ??= List.unmodifiable(_byId.values.toList()..sort(_order));

  /// Bir silme olayının hedeflediği olay id'leri.
  Set<String> get deletedIds => {
        for (final e in _byId.values)
          if (e.type == EventTypes.delete) e.data['targetId'] as String,
      };

  /// Silinmemiş, silme olmayan olaylar (görünümler bunlardan hesaplanır).
  List<Event> get liveEvents {
    final deleted = deletedIds;
    return [
      for (final e in events)
        if (e.type != EventTypes.delete && !deleted.contains(e.id)) e,
    ];
  }

  /// Belirli türdeki canlı olaylar.
  List<Event> live(String type) => [
        for (final e in liveEvents)
          if (e.type == type) e,
      ];

  List<Map<String, Object?>> toJson() => [for (final e in events) e.toJson()];

  static EventLog fromJson(List<Object?> json) => EventLog([
        for (final e in json) Event.fromJson(e as Map<String, Object?>),
      ]);

  static int _order(Event a, Event b) => a.compareOrder(b);
}
