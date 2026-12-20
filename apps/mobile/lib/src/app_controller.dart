/// Uygulama durumu: dil, hub eşleşmesi, açık oturum, eşitleme.
/// Bağımlılık az kalsın diye `ChangeNotifier` kullanılır (ADR-015).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lumen_core/lumen_core.dart';

import 'ai/ai_access.dart';
import 'auth/sign_in.dart';
import 'hub/pairing.dart';
import 'sms/sms_access.dart';
import 'storage/local_store.dart';
import 'sync/transfer_service.dart';

class AppController extends ChangeNotifier {
  AppController({
    required this.store,
    required this.access,
    HubClientFactory? clientFactory,
    TransferService? transfer,
    DateTime Function()? now,
  }) : _clientFactory = clientFactory ?? defaultClientFactory,
       _now = now ?? DateTime.now,
       transfer = transfer ?? TransferService(store);

  final LocalStore store;
  final AccessService access;

  /// Hub olmadan aktarım: QR ve `.lumen` (ADR-016).
  final TransferService transfer;
  final HubClientFactory _clientFactory;
  final DateTime Function() _now;

  ActiveSession? _session;
  bool? _hubReachable;
  bool _syncing = false;

  // ------------------------------------------------------------------ dil

  String get languageCode => localeFor(store.language).code;

  void setLanguage(String code) {
    store.language = localeFor(code).code;
    notifyListeners();
  }

  // ------------------------------------------------------------------ hub

  HubPairing? get pairing => store.pairing;

  /// `null`: henüz denenmedi.
  bool? get hubReachable => _hubReachable;
  DateTime? get lastSync => store.lastSync;
  SyncPath? get lastSyncPath => store.lastSyncPath;
  bool get syncing => _syncing;

  bool _checking = false;
  Timer? _watch;
  DateTime? _lastRelocate;

  /// Hub'a ulaşılamadığında yerel ağda en fazla bu sıklıkla aranır.
  static const relocateEvery = Duration(minutes: 1);

  Future<void> checkHub() async {
    final p = store.pairing;
    if (p == null) {
      _hubReachable = false;
      notifyListeners();
      return;
    }
    if (_checking) return;
    _checking = true;
    bool reachable;
    try {
      reachable = await _ping(p);
      final last = _lastRelocate;
      final now = DateTime.now();
      if (!reachable &&
          (last == null || now.difference(last) >= relocateEvery)) {
        // Hub'ın adresi değişmiş olabilir (DHCP): yerel ağda ara.
        _lastRelocate = now;
        if (await access.relocateHub()) reachable = await _ping(store.pairing!);
      }
    } finally {
      _checking = false;
    }
    if (reachable != _hubReachable) {
      _hubReachable = reachable;
      notifyListeners();
    }
  }

  Future<bool> _ping(HubPairing p) async {
    final client = _clientFactory(p);
    try {
      await client.hubInfo();
      return true;
    } on Object {
      return false;
    } finally {
      client.close();
    }
  }

  /// Ağ durumu kartı yalnızca açılışta ve eşitlemede değil, uygulama açıkken
  /// de güncel kalsın diye hub [every] aralıkla yoklanır. Uygulama arka plana
  /// geçince [stopHubWatch] ile durdurulur; pil ve ağ boşa harcanmaz.
  void startHubWatch({Duration every = const Duration(seconds: 15)}) {
    _watch?.cancel();
    _watch = Timer.periodic(every, (_) => checkHub());
    unawaited(checkHub());
  }

  void stopHubWatch() {
    _watch?.cancel();
    _watch = null;
  }

  @override
  void dispose() {
    stopHubWatch();
    super.dispose();
  }

  /// Eşleşir ama kaydetmez: başka bir okulun hub'ıysa önce kullanıcıya
  /// sorulur ([replacesOtherHub]).
  Future<HubPairing> fetchPairing(PairingCode code) => pairWithHub(code);

  /// Yeni hub başka bir okula aitse, bu cihazdaki hesaplar onunla
  /// doğrulanamaz ve silinmesi gerekir.
  bool replacesOtherHub(HubPairing p) {
    final current = store.pairing;
    return current != null &&
        current.hubId != p.hubId &&
        store.accounts().isNotEmpty;
  }

  void commitPairing(HubPairing p) {
    final current = store.pairing;
    if (current != null && current.hubId != p.hubId) {
      for (final a in store.accounts()) {
        store.wipeAccount(a.id);
      }
      // Ekranda eski okulun "Son eşitleme" saati kalmasın.
      store.clearSyncInfo();
      _session = null;
    }
    store.savePairing(p);
    _hubReachable = true;
    notifyListeners();
  }

  // -------------------------------------------------------------- oturum

  ActiveSession? get session => _session;

  List<LocalAccount> accountsFor(MemberRole role) => [
    for (final a in store.accounts())
      if (a.role == role) a,
  ]..sort((a, b) => a.displayName.compareTo(b.displayName));

  void open(ActiveSession s) {
    _session = s;
    notifyListeners();
  }

  /// Onaylanan aktarımı açık öğretmen oturumuna uygular.
  TransferApplied applyTransfer(TransferImport imp, SyncPath path) {
    final s = _session!;
    final applied = transfer.apply(s.account, imp, path);
    final fresh = store.account(s.account.id);
    _session = fresh == null
        ? null
        : ActiveSession(fresh, access.tokenState(fresh));
    notifyListeners();
    return applied;
  }

  void signOut() {
    _session = null;
    notifyListeners();
  }

  // ---------------------------------------------------- öğretmen verisi

  /// Bugün (yerel takvim günü, UTC gece yarısı).
  DateTime get today => dayOf(_now());

  /// Sınıfın roster'ı. Yerelde yalnızca imzası doğrulanmış roster saklanır.
  Roster? roster(String classId) => store.roster(classId)?.roster;

  String className(String classId) => store.className(classId) ?? classId;

  EventLog eventLog(String classId) => store.eventLog(classId);

  int pendingCount(String classId) => store.pendingEvents(classId).length;

  List<RosterMember> students(String classId) => [
    for (final m in roster(classId)?.members ?? const <RosterMember>[])
      if (m.role == MemberRole.student) m,
  ]..sort((a, b) => a.displayName.compareTo(b.displayName));

  /// Sınıfın Öğrenci Risk Durumu, en riskli öğrenci önce. Dönem bugüne göre
  /// seçilir (ADR-018).
  List<StudentRiskStatus> classRisk(String classId) {
    final asOf = today;
    return evaluateClass(
      eventLog(classId),
      [for (final s in students(classId)) s.id],
      term: termFor(asOf),
      asOf: asOf,
    );
  }

  // ------------------------------------------------- öğrenci ve veli verisi

  /// Açık öğrenci/veli oturumunun sınıfı.
  String? get memberClassId {
    final a = _session?.account;
    if (a == null || a.classIds.isEmpty) return null;
    return a.classIds.first;
  }

  /// Cihazdaki imzalı kesit (ADR-010). Eşitleme ve aktivasyonda doğrulanıp
  /// saklanır; yoksa `null`.
  MemberSlice? memberSlice() {
    final a = _session?.account;
    if (a == null || a.role == MemberRole.teacher) return null;
    return store.slice(a.id)?.slice;
  }

  /// Ekranda gösterilecek öğrenciler: öğrencide kendisi, velide bağlı
  /// öğrencileri (roster'daki sırayla). Başka öğrenci gösterilmez.
  List<RosterMember> memberStudents() {
    final a = _session?.account;
    final classId = memberClassId;
    if (a == null || classId == null) return const [];
    final members = roster(classId)?.members ?? const <RosterMember>[];
    if (a.role == MemberRole.student) {
      return [
        for (final m in members)
          if (m.id == a.id) m,
      ];
    }
    final me = members.where((m) => m.id == a.id).firstOrNull;
    final linked = me?.linkedStudentIds ?? const <String>[];
    return [
      for (final m in members)
        if (m.role == MemberRole.student && linked.contains(m.id)) m,
    ];
  }

  /// Bir öğrencinin özeti, cihazdaki kesitten (Adım 10).
  MemberStudentView memberView(String studentId) => MemberStudentView.build(
    EventLog(memberSlice()?.events ?? const []),
    studentId,
    asOf: today,
  );

  /// Açık öğretmen oturumuyla olay yazar (çevrimdışı çalışır). Hepsi ya
  /// yazılır ya hiçbiri.
  Future<List<Event>> record(
    String classId,
    List<(String type, Map<String, Object?> data)> items,
  ) async {
    final events = await access.recordEvents(_session!.account, classId, items);
    notifyListeners();
    return events;
  }

  /// Sınıfa öğrenci/veli ekler (yalnızca hub'a bağlıyken, ADR-018).
  Future<AddedMember> addMember(
    String classId, {
    required MemberRole role,
    required String displayName,
    String language = 'tr',
    ContactMode contactMode = ContactMode.app,
    List<String> linkedStudentIds = const [],
  }) => _online(
    () => access.addMember(
      _session!.account,
      classId,
      role: role,
      displayName: displayName,
      language: language,
      contactMode: contactMode,
      linkedStudentIds: linkedStudentIds,
    ),
  );

  Future<void> removeMember(String classId, String personId) =>
      _online(() => access.removeMember(_session!.account, classId, personId));

  // ----------------------------------- SMS kuyruğu ve veli numaraları

  /// Hub'daki SMS kuyruğu (ADR-040). Hepsi çevrimiçidir.
  late final SmsAccess sms = SmsAccess(access);

  Future<Map<String, String>> guardianPhones(String classId) =>
      _online(() => sms.phones(_session!.account, classId));

  Future<String> setGuardianPhone(
    String classId,
    String guardianId,
    String phone,
  ) => _online(
    () => sms.setPhone(_session!.account, classId, guardianId, phone),
  );

  Future<void> deleteGuardianPhone(String classId, String guardianId) =>
      _online(() => sms.deletePhone(_session!.account, classId, guardianId));

  Future<List<SmsView>> smsQueue(String classId) =>
      _online(() => sms.list(_session!.account, classId));

  Future<SmsCreateResult> createSms(String classId, List<String> studentIds) =>
      _online(() => sms.create(_session!.account, classId, studentIds));

  Future<SmsView> smsAction(String classId, String smsId, SmsAction action) =>
      _online(() => sms.act(_session!.account, classId, smsId, action));

  // ------------------------------------------- YZ önerisi ve notları

  /// Hub'daki yapay zeka görevleri (ADR-043, ADR-020). Üretim çevrimiçidir;
  /// onaylanan not bir olay olarak çevrimdışı da yazılır.
  late final AiAccess ai = AiAccess(access);

  Future<AiResult> generateAi(
    String classId,
    AiTask task, {
    required String studentId,
    required String locale,
  }) => _online(
    () => ai.generate(
      _session!.account,
      classId,
      task,
      studentId: studentId,
      locale: locale,
    ),
  );

  /// Öğretmenin düzenleyip onayladığı metni `ai_note` olayı olarak yazar.
  Future<Event> shareAiNote(
    String classId, {
    required String studentId,
    required AiResult result,
    required String text,
    required String audience,
  }) async => (await record(classId, [
    (
      EventTypes.aiNote,
      aiNoteData(
        studentId: studentId,
        task: result.task,
        source: result.source,
        locale: result.locale,
        text: text,
        approvedBy: _session!.account.id,
        audience: audience,
      ),
    ),
  ])).single;

  /// Öğretmen cihazındaki tam günlükten bir öğrencinin paylaşılan notları.
  List<AiNote> teacherAiNotes(String classId, String studentId) =>
      aiNotesFor(eventLog(classId), studentId);

  /// Öğrenci/veli cihazındaki kesitten notlar.
  List<AiNote> memberAiNotes(String studentId) =>
      aiNotesFor(EventLog(memberSlice()?.events ?? const []), studentId);

  Future<T> _online<T>(Future<T> Function() f) async {
    try {
      final r = await f();
      _hubReachable = true;
      return r;
    } on SignInError catch (e) {
      if (e.problem == SignInProblem.unreachable) _hubReachable = false;
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  // ------------------------------------------------------------ eşitleme

  Future<SyncReport> sync() async {
    _syncing = true;
    notifyListeners();
    try {
      final report = await access.sync();
      _hubReachable = report.reachedHub || store.accounts().isEmpty;
      final s = _session;
      if (s != null) {
        final fresh = store.account(s.account.id);
        _session = fresh == null
            ? null
            : ActiveSession(fresh, access.tokenState(fresh));
      }
      return report;
    } on SignInError catch (e) {
      if (e.problem == SignInProblem.unreachable) _hubReachable = false;
      rethrow;
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }
}
