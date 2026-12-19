/// Hub iş kuralları: sınıflar, roster yönetimi ve imzası, olay kabulü.
library;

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

/// Hub'ın kendi ürettiği olaylar dışında istemcinin gönderebileceği türler.
const _clientEventTypes = {
  EventTypes.attendance,
  EventTypes.examResult,
  EventTypes.meeting,
  EventTypes.lessonNote,
  EventTypes.assignment,
  EventTypes.consent,
  EventTypes.smsApproval,
  EventTypes.delete,
};

/// `studentId` taşıması ve bu öğrencinin roster'da olması gereken türler.
const _studentEventTypes = {
  EventTypes.attendance,
  EventTypes.examResult,
  EventTypes.meeting,
  EventTypes.consent,
  EventTypes.smsApproval,
};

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
  final SecretKey _dataKey;
  final Map<String, EncryptedEventStore> _stores;
  final Future<EncryptedEventStore> Function(String) _openStore;
  final EventWriter writer;
  final ActivationLimiter limiter;
  final DateTime Function() _clock;

  HubState get state => _stateStore.state;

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
      final a = state.accountById(id);
      if (a == null) throw HubError.badRequest('öğretmen bulunamadı: $id');
      teachers.add(a);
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

    final language = (body['language'] as String?) ?? defaultLocale.code;
    if (!supportedLocales.any((l) => l.code == language)) {
      throw HubError.badRequest('desteklenmeyen dil: $language');
    }
    final contactMode = switch (body['contactMode'] ?? 'app') {
      'app' => ContactMode.app,
      'sms' => ContactMode.sms,
      _ =>
        throw HubError.badRequest('iletişim tercihi "app" veya "sms" olmalı'),
    };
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
  Future<(String, String)> _uniqueInviteCode() async {
    final now = _clock();
    final active = {
      for (final i in state.invites)
        if (i.isActive(now)) i.codeHash,
    };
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
  Future<AppendSummary> appendEvents(String classId, List<Event> events) async {
    final store = _stores[classId];
    if (store == null) throw HubError.notFound('sınıf bulunamadı');
    final r = roster(classId).roster;
    final batchIds = {for (final e in events) e.id};

    for (var i = 0; i < events.length; i++) {
      final e = events[i];
      String where(String msg) => '$i. olay (${e.id}): $msg';
      if (!_clientEventTypes.contains(e.type)) {
        throw HubError.badRequest(where('izin verilmeyen tür "${e.type}"'));
      }
      if (_studentEventTypes.contains(e.type)) {
        final sid = e.data['studentId'];
        if (sid is! String || r.member(sid)?.role != MemberRole.student) {
          throw HubError.badRequest(where('öğrenci roster\'da yok'));
        }
      }
      switch (e.type) {
        case EventTypes.attendance:
          _requireDay(e, where);
          if (e.data['status'] != 'present' && e.data['status'] != 'absent') {
            throw HubError.badRequest(
                where('durum "present" veya "absent" olmalı'));
          }
        case EventTypes.examResult:
          _requireDay(e, where);
          final score = e.data['score'];
          final max = e.data['maxScore'] ?? 100;
          if (e.data['examId'] is! String ||
              score is! num ||
              max is! num ||
              max <= 0 ||
              score < 0 ||
              score > max) {
            throw HubError.badRequest(where('geçersiz sınav notu'));
          }
        case EventTypes.meeting:
          _requireDay(e, where);
        case EventTypes.delete:
          final target = e.data['targetId'];
          if (target is! String ||
              !(store.log.contains(target) || batchIds.contains(target))) {
            throw HubError.badRequest(where('silinecek olay bulunamadı'));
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

  void _requireDay(Event e, String Function(String) where) {
    final d = e.data['date'];
    try {
      if (d is! String || formatDay(parseDay(d)) != d) {
        throw const FormatException();
      }
    } on FormatException {
      throw HubError.badRequest(where('tarih YYYY-AA-GG olmalı'));
    }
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
