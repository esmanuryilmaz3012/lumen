/// Hub iş kuralları: sınıflar, roster yönetimi ve imzası, olay kabulü.
library;

import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';

import 'auth/auth_service.dart';
import 'crypto/keystore.dart' show randomBytes;
import 'auth/activation_limiter.dart';
import 'crypto/secret_hash.dart';
import 'store/encrypted_log.dart';
import 'store/hub_state.dart';

/// HTTP durum koduna eşlenen iş hatası.
class HubError implements Exception {
  HubError(this.status, this.code, this.message);

  HubError.badRequest(String message) : this(400, 'invalid_request', message);
  HubError.forbidden([String message = 'bu işlem için yetkiniz yok'])
      : this(403, 'forbidden', message);
  HubError.notFound(String message) : this(404, 'not_found', message);

  final int status;
  final String code;
  final String message;

  @override
  String toString() => 'HubError($status, $code): $message';
}

/// Davet kodunun geçerlilik süresi (varsayım, ADR-014).
const inviteLifetime = Duration(days: 7);

class AddMemberResult {
  AddMemberResult(
      this.member, this.roster, this.inviteCode, this.inviteExpiresAt);

  final RosterMember member;
  final SignedRoster roster;

  /// Yalnızca bu yanıtta görünür; diskte anahtarlı özeti tutulur.
  /// SMS ile bilgilendirilen veli giriş yapamadığı için kod üretilmez.
  final String? inviteCode;
  final DateTime? inviteExpiresAt;
}

class ActivationGrant {
  ActivationGrant({
    required this.token,
    required this.expiresAt,
    required this.member,
    required this.classInfo,
    required this.roster,
    required this.slice,
  });

  final String token;
  final DateTime expiresAt;
  final RosterMember member;
  final ClassInfo classInfo;

  /// Kişinin göreceği üyeler, imzalı (Roster.sliceFor).
  final SignedRoster roster;
  final SignedSlice slice;

  Map<String, Object?> toJson() => {
        'token': token,
        'expiresAt': expiresAt.toIso8601String(),
        'person': {
          ...member.toJson(),
          'classId': classInfo.id,
          'className': classInfo.name,
        },
        'roster': roster.toJson(),
        'slice': slice.toJson(),
      };
}

class AppendSummary {
  AppendSummary(this.added, this.duplicates, this.lastSeq);

  final int added;
  final int duplicates;
  final int lastSeq;
}

class HubService {
  HubService({
    required HubStateStore stateStore,
    required this.auth,
    required this.signer,
    required this.syncKeys,
    required SecretKey dataKey,
    required Map<String, EncryptedEventStore> eventStores,
    required Future<EncryptedEventStore> Function(String classId) openStore,
    required this.writer,
    DateTime Function()? clock,
    ActivationLimiter? limiter,
  })  : limiter = limiter ?? ActivationLimiter(clock: clock),
        _stateStore = stateStore,
        _dataKey = dataKey,
        _stores = eventStores,
        _openStore = openStore,
        _clock = clock ?? (() => DateTime.now().toUtc());

  final HubStateStore _stateStore;
  final AuthService auth;
  final RosterSigner signer;

  /// X25519 eşitleme anahtarı: `/sync` ve `/me/sync` yükleri buna şifrelenir.
  final SyncKeyPair syncKeys;
  final SecretKey _dataKey;
  final Map<String, EncryptedEventStore> _stores;
  final Future<EncryptedEventStore> Function(String) _openStore;
  final EventWriter writer;
  final ActivationLimiter limiter;
  final DateTime Function() _clock;

  HubState get state => _stateStore.state;

  DateTime now() => _clock();

  Future<void> saveState() => _stateStore.save();

  /// Sınıfın olay günlüğü (salt okunur kullanım için).
  EventLog classLog(String classId) {
    final store = _stores[classId];
    if (store == null) throw HubError.notFound('sınıf bulunamadı');
    return store.log;
  }

  /// Hub'ın kendi ürettiği olayı (ör. `sms_approval`) sınıf günlüğüne yazar.
  Future<Event> appendHubEvent(
    String classId,
    String type,
    Map<String, Object?> data,
  ) async {
    final store = _stores[classId];
    if (store == null) throw HubError.notFound('sınıf bulunamadı');
    final event = writer.create(type, data);
    await store.append(event);
    return event;
  }

  // ---------------------------------------------------------------- hesaplar

  Future<Account> createTeacher({
    required String username,
    required String displayName,
    required String password,
    required String pin,
  }) =>
      auth.createAccount(
        username: username,
        displayName: displayName,
        role: AccountRole.teacher,
        password: password,
        pin: pin,
      );

  /// Öğretmen hesapları (yönetici ekranı için; şifre/PIN özeti içermez).
  List<Account> teachers() => [
        for (final a in state.accounts)
          if (a.role == AccountRole.teacher) a,
      ];

  Account _teacherAccount(String id) {
    final a = state.accountById(id);
    if (a == null || a.role != AccountRole.teacher) {
      throw HubError.badRequest('öğretmen bulunamadı: $id');
    }
    return a;
  }

  // ---------------------------------------------------------------- sınıflar

  List<ClassInfo> classesFor(Account account) =>
      account.role == AccountRole.admin
          ? List.of(state.classes)
          : [
              for (final c in state.classes)
                if (c.teacherIds.contains(account.id)) c,
            ];

  Future<ClassInfo> createClass(String name, List<String> teacherIds) async {
    if (name.trim().isEmpty) throw HubError.badRequest('sınıf adı boş olamaz');
    final teachers = <Account>[];
    for (final id in teacherIds.toSet()) {
      teachers.add(_teacherAccount(id));
    }
    if (teachers.isEmpty) {
      throw HubError.badRequest('sınıfın en az bir öğretmeni olmalı');
    }
    final info = ClassInfo(
      id: 'sinif-${_hex(randomBytes(4))}',
      name: name.trim(),
      teacherIds: [for (final t in teachers) t.id],
    );
    _stores[info.id] = await _openStore(info.id);
    state.classes.add(info);
    await _publishRoster(
      info.id,
      [
        for (final t in teachers)
          RosterMember(
            id: t.id,
            role: MemberRole.teacher,
            displayName: t.displayName,
          ),
      ],
      version: 1,
    );
    return info;
  }

  /// Var olan sınıfa öğretmen ekler; roster yeni sürümle imzalanır. Öğretmen
  /// zaten sınıftaysa hiçbir şey değişmez.
  Future<ClassInfo> addTeacherToClass(String classId, String teacherId) async {
    final c = state.classById(classId);
    if (c == null) throw HubError.notFound('sınıf bulunamadı');
    final t = _teacherAccount(teacherId);
    if (c.teacherIds.contains(t.id)) return c;
    final current = roster(classId).roster;
    c.teacherIds.add(t.id);
    await _publishRoster(
      classId,
      [
        ...current.members,
        RosterMember(
          id: t.id,
          role: MemberRole.teacher,
          displayName: t.displayName,
        ),
      ],
      version: current.version + 1,
    );
    return c;
  }

  /// Sınıfın öğretmeni değilse 403, sınıf yoksa 404.
  ClassInfo requireTeacherOf(Account account, String classId) {
    final c = state.classById(classId);
    if (c == null) throw HubError.notFound('sınıf bulunamadı');
    if (!c.teacherIds.contains(account.id)) throw HubError.forbidden();
    return c;
  }

  SignedRoster roster(String classId) {
    final r = state.rosters[classId];
    if (r == null) throw HubError.notFound('roster bulunamadı');
    return r;
  }

  // ------------------------------------------------------------------ roster

  Future<AddMemberResult> addMember(
    String classId,
    Map<String, Object?> body,
  ) async {
    final current = roster(classId).roster;
    final role = switch (body['role']) {
      'student' => MemberRole.student,
      'guardian' => MemberRole.guardian,
      _ => throw HubError.badRequest('rol "student" veya "guardian" olmalı'),
    };
    final displayName = (body['displayName'] as String?)?.trim() ?? '';
    if (displayName.isEmpty) throw HubError.badRequest('ad boş olamaz');

    final language = _language(body['language'] ?? defaultLocale.code);
    final contactMode = _contactMode(body['contactMode'] ?? 'app');
    if (role == MemberRole.student && contactMode == ContactMode.sms) {
      throw HubError.badRequest('SMS tercihi yalnızca veliler içindir');
    }
    final linked = [
      for (final s in (body['linkedStudentIds'] as List<Object?>? ?? const []))
        s! as String,
    ];
    if (role == MemberRole.student && linked.isNotEmpty) {
      throw HubError.badRequest('öğrenci kaydı bağlı öğrenci içeremez');
    }
    if (role == MemberRole.guardian) {
      if (linked.isEmpty) {
        throw HubError.badRequest('veli en az bir öğrenciye bağlı olmalı');
      }
      for (final s in linked) {
        if (current.member(s)?.role != MemberRole.student) {
          throw HubError.badRequest('bağlı öğrenci roster\'da yok: $s');
        }
      }
    }

    final requestedId = body['id'] as String?;
    if (requestedId != null) {
      if (!RegExp(r'^[A-Za-z0-9_-]{1,40}$').hasMatch(requestedId)) {
        throw HubError.badRequest('geçersiz kişi id\'si');
      }
      if (current.member(requestedId) != null) {
        throw HubError(409, 'conflict', 'bu id roster\'da zaten var');
      }
    }
    final member = RosterMember(
      id: requestedId ??
          '${role == MemberRole.student ? 'ogr' : 'veli'}-${_hex(randomBytes(4))}',
      role: role,
      displayName: displayName,
      language: language,
      contactMode: contactMode,
      linkedStudentIds: linked,
    );

    String? code;
    DateTime? expiresAt;
    if (!(role == MemberRole.guardian && contactMode == ContactMode.sms)) {
      final (newCode, codeHash) = await _uniqueInviteCode();
      code = newCode;
      expiresAt = _clock().add(inviteLifetime);
      state.invites.add(
        Invite(
          codeHash: codeHash,
          classId: classId,
          personId: member.id,
          expiresAt: expiresAt,
        ),
      );
    }
    final signed = await _publishRoster(
        classId,
        [
          ...current.members,
          member,
        ],
        version: current.version + 1);
    return AddMemberResult(member, signed, code, expiresAt);
  }

  /// Dil kodu desteklenen dillerden biri mi (tr/ar/en, ADR-012)?
  static String _language(Object? value) {
    if (value is! String || !supportedLocales.any((l) => l.code == value)) {
      throw HubError.badRequest('desteklenmeyen dil: $value');
    }
    return value;
  }

  static ContactMode _contactMode(Object? value) => switch (value) {
        'app' => ContactMode.app,
        'sms' => ContactMode.sms,
        _ =>
          throw HubError.badRequest('iletişim tercihi "app" veya "sms" olmalı'),
      };

  /// Davet kodunu yeniler (#9, ADR-042). Kişinin aktif davetleri geçersiz
  /// olur. SMS tercihli veli giriş yapmadığı için ona kod üretilmez. Mevcut
  /// oturumlar kapanmaz.
  ///
  /// [demoCode]: yalnızca demo verisi betiği içindir (`seed.dart --demo`,
  /// ADR-033); sabit kod üretir. API bu parametreyi hiçbir zaman geçirmez.
  Future<(String, DateTime)> renewInvite(
    String classId,
    String personId, {
    String? demoCode,
  }) async {
    final target = roster(classId).roster.member(personId);
    if (target == null) throw HubError.notFound('kişi roster\'da yok');
    if (target.role == MemberRole.teacher) {
      throw HubError.badRequest('öğretmene davet kodu üretilmez');
    }
    if (target.role == MemberRole.guardian &&
        target.contactMode == ContactMode.sms) {
      throw HubError.badRequest('SMS tercihli veliye davet kodu üretilmez');
    }
    _dropActiveInvites(classId, personId);
    final (code, codeHash) = await _uniqueInviteCode(demoCode);
    final expiresAt = _clock().add(inviteLifetime);
    state.invites.add(
      Invite(
        codeHash: codeHash,
        classId: classId,
        personId: personId,
        expiresAt: expiresAt,
      ),
    );
    await _stateStore.save();
    return (code, expiresAt);
  }

  /// Velinin dilini ve iletişim tercihini günceller (#9, ADR-042). Değişiklik
  /// yoksa roster yeniden imzalanmaz.
  Future<(RosterMember, SignedRoster)> updateGuardian(
    String classId,
    String personId,
    Map<String, Object?> body,
  ) async {
    final current = roster(classId);
    final target = current.roster.member(personId);
    if (target == null) throw HubError.notFound('kişi roster\'da yok');
    if (target.role != MemberRole.guardian) {
      throw HubError.badRequest('yalnızca veli bilgisi güncellenir');
    }
    final unknown = body.keys.toSet().difference({'language', 'contactMode'});
    if (unknown.isNotEmpty) {
      throw HubError.badRequest('güncellenemeyen alan: ${unknown.join(', ')}');
    }
    final language = body.containsKey('language')
        ? _language(body['language'])
        : target.language;
    final contactMode = body.containsKey('contactMode')
        ? _contactMode(body['contactMode'])
        : target.contactMode;
    if (language == target.language && contactMode == target.contactMode) {
      return (target, current);
    }
    final updated = RosterMember(
      id: target.id,
      role: target.role,
      displayName: target.displayName,
      language: language,
      contactMode: contactMode,
      linkedStudentIds: target.linkedStudentIds,
    );
    if (contactMode == ContactMode.sms) _dropActiveInvites(classId, personId);
    final signed = await _publishRoster(
      classId,
      [
        for (final m in current.roster.members) m.id == personId ? updated : m,
      ],
      version: current.roster.version + 1,
    );
    return (updated, signed);
  }

  void _dropActiveInvites(String classId, String personId) {
    final now = _clock();
    state.invites.removeWhere(
      (i) => i.classId == classId && i.personId == personId && i.isActive(now),
    );
  }

  // ------------------------------------------------------- müdür görünümü

  /// Müdür için sınıf listesi (#8): yalnızca ad ve öğrenci sayısı.
  List<Map<String, Object?>> adminClasses() => [
        for (final c in state.classes)
          {
            'id': c.id,
            'name': c.name,
            'studentCount': roster(c.id)
                .roster
                .members
                .where((m) => m.role == MemberRole.student)
                .length,
          },
      ];

  /// Müdür için sınıfın risk girdileri (#8, ADR-018, ADR-042). Ham olay,
  /// veli veya iletişim bilgisi dönmez; yalnızca üç parametrenin girdileri.
  Map<String, Object?> classRiskInputs(String classId) {
    final store = _stores[classId];
    if (state.classById(classId) == null || store == null) {
      throw HubError.notFound('sınıf bulunamadı');
    }
    final asOf = dayOf(_clock());
    final term = termFor(asOf);
    final students = roster(classId)
        .roster
        .members
        .where((m) => m.role == MemberRole.student)
        .toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
    return {
      'classId': classId,
      'term': {'start': formatDay(term.start), 'end': formatDay(term.end)},
      'asOf': formatDay(asOf),
      'students': [
        for (final m in students)
          {
            'studentId': m.id,
            'displayName': m.displayName,
            'inputs': riskInputsFromLog(
              store.log,
              m.id,
              term: term,
              asOf: asOf,
            ).toJson(),
          },
      ],
    };
  }

  Future<SignedRoster> removeMember(String classId, String personId) async {
    final current = roster(classId).roster;
    final target = current.member(personId);
    if (target == null) throw HubError.notFound('kişi roster\'da yok');
    if (target.role == MemberRole.teacher) {
      throw HubError.badRequest('öğretmen bu yolla çıkarılamaz');
    }
    final members = [
      for (final m in current.members)
        if (m.id != personId)
          target.role == MemberRole.student &&
                  m.linkedStudentIds.contains(personId)
              ? RosterMember(
                  id: m.id,
                  role: m.role,
                  displayName: m.displayName,
                  language: m.language,
                  contactMode: m.contactMode,
                  linkedStudentIds: [
                    for (final s in m.linkedStudentIds)
                      if (s != personId) s,
                  ],
                )
              : m,
    ];
    state.invites.removeWhere(
      (i) => i.classId == classId && i.personId == personId,
    );
    // Veli numarası roster'dan çıkınca tutulmaz (KVKK, ADR-040).
    state.contacts.remove(contactKey(classId, personId));
    // Çıkarılan kişinin oturumu silinmez: her istekte roster denetlenir ve
    // 403 `not_in_roster` döner. Böylece cihaz bu sinyali kaçırsa bile bir
    // sonraki eşitlemede yine alır ve yerel veriyi siler (§3.2, ADR-007).
    return _publishRoster(classId, members, version: current.version + 1);
  }

  /// Yeni sürümü imzalar, kaydeder ve denetim izi için `roster_change` olayı yazar.
  Future<SignedRoster> _publishRoster(
    String classId,
    List<RosterMember> members, {
    required int version,
  }) async {
    final signed = await signer.sign(
      Roster(
        classId: classId,
        version: version,
        issuedAt: _clock().toIso8601String(),
        members: members,
      ),
    );
    state.rosters[classId] = signed;
    await _stateStore.save();
    await _stores[classId]!.append(
      writer.create(EventTypes.rosterChange, {'rosterVersion': version}),
    );
    return signed;
  }

  Future<String> _inviteHash(String code) =>
      keyedHash(_dataKey, 'invite|$code');

  /// Davet kodu sınıf bağımsız tekildir: kişi kodu girerken sınıfını bilmez.
  /// Aktif bir davetle çakışırsa yeni kod çekilir.
  Future<(String, String)> _uniqueInviteCode([String? fixed]) async {
    final now = _clock();
    final active = {
      for (final i in state.invites)
        if (i.isActive(now)) i.codeHash,
    };
    if (fixed != null) {
      final hash = await _inviteHash(fixed);
      if (active.contains(hash)) throw StateError('davet kodu kullanımda');
      return (fixed, hash);
    }
    final rnd = Random.secure();
    while (true) {
      final code = rnd.nextInt(1000000).toString().padLeft(6, '0');
      final hash = await _inviteHash(code);
      if (!active.contains(hash)) return (code, hash);
    }
  }

  // ----------------------------------------------------- öğrenci ve veli

  /// Davet koduyla aktivasyon (§3.3). Kod tek kullanımlıktır. Hatalı
  /// denemeler [limiter] ile sınırlanır; 6 haneli kod tahmin edilemez hâle gelir.
  Future<ActivationGrant> activate(String code,
      {required String clientIp}) async {
    limiter.check(clientIp);
    final now = _clock();
    final normalized = code.trim();
    Invite? invite;
    if (RegExp(r'^\d{6}$').hasMatch(normalized)) {
      final hash = await _inviteHash(normalized);
      for (final i in state.invites) {
        if (i.codeHash == hash && i.isActive(now)) invite = i;
      }
    }
    final member = invite == null
        ? null
        : state.rosters[invite.classId]?.roster.member(invite.personId);
    if (invite == null || member == null) {
      limiter.fail(clientIp);
      throw HubError(
        400,
        'invalid_invite',
        'davet kodu geçersiz, kullanılmış veya süresi dolmuş',
      );
    }
    limiter.succeed(clientIp);
    if (member.role == MemberRole.guardian &&
        member.contactMode == ContactMode.sms) {
      throw HubError(
          403, 'sms_only', 'bu veli yalnızca SMS ile bilgilendirilir');
    }

    invite.usedAt = now;
    final (token, expiresAt) = await auth.createMemberSession(
      MemberSubject(
        classId: invite.classId,
        personId: member.id,
        role: member.role,
      ),
    );
    final (rosterSlice, slice) = await memberSync(invite.classId, member.id);
    return ActivationGrant(
      token: token,
      expiresAt: expiresAt,
      member: member,
      classInfo: state.classById(invite.classId)!,
      roster: rosterSlice,
      slice: slice,
    );
  }

  /// Üyenin hâlâ roster'da ve giriş hakkıyla olduğunu denetler. Değilse
  /// 403 `not_in_roster` (§3.2). Oturum bilerek silinmez: sinyal her
  /// istekte tekrarlanır; belirteç süresi dolunca oturum kendiliğinden düşer.
  Future<RosterMember> requireActiveMember(Session session) async {
    final subject = session.member!;
    final member =
        state.rosters[subject.classId]?.roster.member(subject.personId);
    final allowed = member != null &&
        member.role == subject.role &&
        !(member.role == MemberRole.guardian &&
            member.contactMode == ContactMode.sms);
    if (!allowed) {
      throw HubError(
        403,
        'not_in_roster',
        'bu kişi artık sınıf listesinde değil',
      );
    }
    return member;
  }

  /// Üyenin güncel imzalı roster kesiti ve olay kesiti (ADR-010).
  Future<(SignedRoster, SignedSlice)> memberSync(
    String classId,
    String personId,
  ) async {
    final roster = this.roster(classId).roster;
    return (
      await signer.sign(roster.sliceFor(personId)),
      await signer.signSlice(
        MemberSlice.project(
          log: _stores[classId]!.log,
          roster: roster,
          personId: personId,
          issuedAt: _clock().toIso8601String(),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ olaylar

  /// Olayları doğrular ve ekler. Önce hepsi doğrulanır; biri bile geçersizse
  /// hiçbiri yazılmaz. Aynı olay tekrar gelirse yinelenen sayılır.
  ///
  /// [sender] verilirse `ai_note` olaylarında onaylayanın gönderen öğretmen
  /// olduğu da denetlenir (#33, ADR-046).
  Future<AppendSummary> appendEvents(
    String classId,
    List<Event> events, {
    Account? sender,
  }) async {
    final store = _stores[classId];
    if (store == null) throw HubError.notFound('sınıf bulunamadı');
    try {
      validateClientEvents(
        roster(classId).roster,
        events,
        exists: store.log.contains,
      );
    } on EventRuleError catch (e) {
      throw HubError.badRequest(e.toString());
    }
    if (sender != null) {
      for (final e in events) {
        if (approverProblem(e, sender) case final problem?) {
          throw HubError.badRequest('${e.id}: $problem');
        }
      }
    }

    var added = 0;
    var duplicates = 0;
    for (final e in events) {
      final outcome = await store.append(e);
      if (outcome == AppendOutcome.added) {
        added++;
      } else {
        duplicates++;
      }
    }
    writer.observe(events);
    return AppendSummary(added, duplicates, store.lastSeq);
  }

  /// `ai_note`'u onaylayan, gönderen öğretmen olmalı (#33, ADR-046). Core
  /// kuralı (`aiNoteProblem`) yalnızca onaylayanın roster'da öğretmen olduğunu
  /// bilir; oturumu bilen hub bunu ekler. Öğretmenin roster kişi id'si hesap
  /// id'siyle aynıdır.
  static String? approverProblem(Event e, Account sender) =>
      e.type == EventTypes.aiNote && e.data['approvedBy'] != sender.id
          ? 'not başka bir öğretmen adına onaylanamaz'
          : null;

  // -------------------------------------------------- kurtarma (ADR-044)

  /// Hub'ın kendi yazdığı ve kurtarmada cihazdan geri alınabilen olay türleri.
  static const hubAuthoredTypes = {
    EventTypes.rosterChange,
    EventTypes.smsApproval,
  };

  /// Etkin kurtarma dönemi; yoksa veya süresi dolduysa `null`.
  RecoveryInfo? get activeRecovery {
    final r = state.recovery;
    return r != null && r.isActive(_clock()) ? r : null;
  }

  /// Yedekten geri yüklemeden sonra çağrılır: yeni bir kurtarma dönemi açar.
  Future<RecoveryInfo> startRecovery() async {
    final epoch = [
      for (final b in randomBytes(12)) b.toRadixString(16).padLeft(2, '0'),
    ].join();
    final r = RecoveryInfo(epoch: epoch, startedAt: _clock());
    state.recovery = r;
    await _stateStore.save();
    return r;
  }

  Future<void> endRecovery() async {
    state.recovery = null;
    await _stateStore.save();
  }

  void _requireRecovery() {
    if (activeRecovery == null) {
      throw HubError(409, 'not_in_recovery',
          'hub kurtarma döneminde değil (yalnızca yedekten geri yüklemeden sonra)');
    }
  }

  /// Cihazın elindeki son imzalı roster. İmza hub'ın kendi anahtarıyla
  /// doğrulanır; sürüm büyükse olduğu gibi benimsenir. Döner: (sürüm, benimsendi).
  Future<(int, bool)> recoverRoster(String classId, SignedRoster signed) async {
    _requireRecovery();
    final current = roster(classId);
    if (signed.roster.classId != classId) {
      throw HubError.badRequest('roster başka bir sınıfa ait');
    }
    try {
      await RosterVerifier(signer.publicKey).verify(signed);
    } on RosterVerificationError catch (e) {
      throw HubError.badRequest('roster doğrulanamadı: ${e.reason}');
    }
    if (signed.roster.version <= current.roster.version) {
      return (current.roster.version, false);
    }
    state.rosters[classId] = signed;
    await _stateStore.save();
    return (signed.roster.version, true);
  }

  /// Cihazın sınıf günlüğündeki olaylar. Her olay ayrı değerlendirilir: kurala
  /// uyan cihaz olayı veya hub'ın kendi yazdığı olay kabul edilir.
  ///
  /// [approverProblem] burada uygulanmaz: cihaz, başka öğretmenlerin
  /// onayladığı notlar dahil eski günlüğünün tamamını geri verir (ADR-046).
  Future<({int added, int duplicates, List<RejectedEvent> rejected})>
      recoverEvents(String classId, List<Event> events) async {
    _requireRecovery();
    final store = _stores[classId];
    if (store == null) throw HubError.notFound('sınıf bulunamadı');
    final r = roster(classId).roster;
    final batch = {for (final e in events) e.id};
    var added = 0;
    var duplicates = 0;
    final rejected = <RejectedEvent>[];
    final ok = <Event>[];
    for (final e in events) {
      final existing = store.log[e.id];
      if (existing != null) {
        if (existing.canonical == e.canonical) {
          duplicates++;
        } else {
          rejected
              .add(RejectedEvent(e.id, 'aynı id ile farklı içerikte olay var'));
        }
        continue;
      }
      final String? problem;
      if (e.deviceId == writer.deviceId) {
        problem = hubAuthoredTypes.contains(e.type)
            ? null
            : 'hub kimliğiyle izin verilmeyen tür "${e.type}"';
      } else {
        problem = clientEventProblem(r, e,
            exists: (id) => store.log.contains(id) || batch.contains(id));
      }
      if (problem != null) {
        rejected.add(RejectedEvent(e.id, problem));
        continue;
      }
      try {
        if (await store.append(e) == AppendOutcome.added) {
          added++;
          ok.add(e);
        } else {
          duplicates++;
        }
      } on EventConflictError {
        rejected
            .add(RejectedEvent(e.id, 'aynı id ile farklı içerikte olay var'));
      }
    }
    writer.observe(ok);
    return (added: added, duplicates: duplicates, rejected: rejected);
  }

  /// Öğretmen cihazının LAN eşitlemesi (ADR-016): gönderir ve alır.
  ///
  /// Toplu ekleme ucundan ([appendEvents]) farkı: kurala uymayan olay bütün
  /// isteği düşürmez, yalnızca kendisi reddedilir. Böylece çevrimdışıyken
  /// sınıftan çıkarılan bir öğrenci için girilmiş yoklama, cihazın sonraki
  /// bütün eşitlemelerini kilitlemez; cihaz reddedilen olayı günlüğünden
  /// çıkarır ve kullanıcıya söyler.
  /// Öğretmen cihazının Ed25519 anahtarını sertifikalar (ADR-016). Sertifika
  /// belirteç ömrü kadar geçerlidir ve her LAN eşitlemesinde yenilenir.
  Future<SignedDeviceCertificate?> _deviceCertificate(
    Account account,
    HubSyncRequest request,
    Iterable<String> classIds,
  ) async {
    final key = request.devicePublicKey;
    if (key == null) return null;
    final List<int> bytes;
    try {
      bytes = base64.decode(key);
    } on FormatException {
      throw HubError.badRequest('cihaz anahtarı geçersiz');
    }
    if (bytes.length != 32) {
      throw HubError.badRequest('cihaz anahtarı 32 bayt olmalı');
    }
    final now = _clock();
    return signDeviceCertificate(
      signer,
      DeviceCertificate(
        deviceId: request.deviceId,
        accountId: account.id,
        displayName: account.displayName,
        classIds: classIds,
        publicKey: key,
        issuedAt: now,
        expiresAt: now.add(tokenLifetime),
      ),
    );
  }

  Future<HubSyncResponse> teacherSync(
    Account account,
    HubSyncRequest request,
  ) async {
    if (account.role != AccountRole.teacher) throw HubError.forbidden();
    final mine = {for (final c in classesFor(account)) c.id: c};
    final pushes = <String, ClassPush>{};
    for (final p in request.classes) {
      if (pushes.containsKey(p.classId)) {
        throw HubError.badRequest('sınıf iki kez gönderildi: ${p.classId}');
      }
      pushes[p.classId] = p;
    }
    final pushed = pushes.values.fold<int>(0, (n, p) => n + p.events.length);
    if (pushed > hubSyncPageSize) {
      throw HubError.badRequest('tek istekte en fazla $hubSyncPageSize olay');
    }

    final pulls = <ClassPull>[];
    for (final c in mine.values) {
      final store = _stores[c.id];
      if (store == null) continue;
      final push = pushes[c.id];
      final accepted = <String>[];
      final rejected = <RejectedEvent>[];
      if (push != null && push.events.isNotEmpty) {
        final r = roster(c.id).roster;
        final ok = <Event>[];
        final okIds = <String>{};
        for (final e in push.events) {
          final problem = clientEventProblem(
                r,
                e,
                exists: (id) => store.log.contains(id) || okIds.contains(id),
              ) ??
              // Yalnızca bu cihazın ürettiği notlar: QR/.lumen ile başka
              // öğretmenden aktarılan notlar da bu yoldan gelir (ADR-046).
              (e.deviceId == request.deviceId
                  ? approverProblem(e, account)
                  : null);
          final existing =
              store.log[e.id] ?? ok.where((o) => o.id == e.id).firstOrNull;
          if (problem != null) {
            rejected.add(RejectedEvent(e.id, problem));
          } else if (existing != null && existing.canonical != e.canonical) {
            rejected.add(
              RejectedEvent(e.id, 'aynı id ile farklı içerikte olay var'),
            );
          } else {
            if (existing == null) ok.add(e);
            okIds.add(e.id);
            accepted.add(e.id);
          }
        }
        for (final e in ok) {
          await store.append(e);
        }
        writer.observe(ok);
      }
      // Cihaz hub'ın bildiğinden ileri bir sıra söylerse (hub yedekten geri
      // yüklendi) baştan gönderilir: küme birleşimi yinelenenleri eler.
      var since = push?.sinceSeq ?? 0;
      if (since < 0 || since > store.lastSeq) since = 0;
      final all = store.since(since);
      final page = all.take(hubSyncPageSize).toList();
      pulls.add(
        ClassPull(
          classId: c.id,
          roster: roster(c.id),
          events: [for (final s in page) s.event],
          lastSeq: page.isEmpty ? since : page.last.seq,
          hasMore: all.length > page.length,
          accepted: accepted,
          rejected: rejected,
        ),
      );
    }
    return HubSyncResponse(
      classes: pulls,
      dropped: [
        for (final id in pushes.keys)
          if (!mine.containsKey(id)) id,
      ],
      certificate: await _deviceCertificate(account, request, mine.keys),
    );
  }

  List<StoredEvent> eventsSince(String classId, int seq) {
    final store = _stores[classId];
    if (store == null) throw HubError.notFound('sınıf bulunamadı');
    return store.since(seq);
  }

  int lastSeq(String classId) => _stores[classId]?.lastSeq ?? 0;
}

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
