/// Hub SMS kuyruğu ve gateway eşleşmesi (Adım 8, §6, ADR-040, ADR-041).
///
/// Kurallar:
/// - Öğretmen onayı olmadan hiçbir mesaj gateway'e verilmez.
/// - Veli rızası olmayan öğrenci için kuyruğa girilemez; rıza taslakta, onayda
///   ve gateway'e teslimden hemen önce olmak üzere üç kez denetlenir.
/// - Mesaj metni yalnızca Katman 1 risk şablonundan üretilir: serbest metin
///   olmadığı için sağlık veya aile bilgisi SMS'e giremez.
/// - Veli telefonu yalnızca hub'da durur; öğretmen maskeli hâlini görür,
///   numaranın tamamını yalnızca gateway gönderim anında alır.
library;

import 'dart:math';

import 'package:lumen_core/lumen_core.dart';

import '../auth/activation_limiter.dart';
import '../crypto/keystore.dart' show randomBytes;
import '../hub_service.dart';
import '../store/hub_state.dart';

/// Gateway'e verilen mesajın kira süresi: bu sürede durum bildirilmezse mesaj
/// yeniden verilir (ADR-041).
const smsLeaseDuration = Duration(minutes: 5);

/// Tek kuyruk isteğinde gateway'e verilen en fazla mesaj.
const gatewayBatchSize = 10;

/// Gateway eşleşme kodunun geçerlilik süresi.
const gatewayPairingLifetime = Duration(minutes: 10);

/// Kuyruğa alınmama nedenleri; i18n anahtarı `sms.skip.<kod>`.
abstract final class SmsSkipReason {
  static const noConsent = 'no_consent';
  static const noPhone = 'no_phone';
  static const noSmsGuardian = 'no_sms_guardian';
  static const alreadyQueued = 'already_queued';
}

/// Onaylı mesajın gönderilmeden durdurulma nedenleri (rıza dışında).
abstract final class SmsStopReason {
  static const notInRoster = 'not_in_roster';
  static const noPhone = 'no_phone';
}

final _reasonPattern = RegExp(r'^[a-z0-9_]{1,40}$');

/// Türkiye okul takvimine göre varsayılan dönem (varsayım, ADR-040):
/// 1. dönem 1 Eylül – 31 Ocak, 2. dönem 1 Şubat – 31 Ağustos.
Term defaultTermFor(DateTime now) {
  final y = now.year;
  if (now.month >= 9) {
    return Term(start: DateTime.utc(y, 9), end: DateTime.utc(y + 1, 1, 31));
  }
  if (now.month == 1) {
    return Term(start: DateTime.utc(y - 1, 9), end: DateTime.utc(y, 1, 31));
  }
  return Term(start: DateTime.utc(y, 2), end: DateTime.utc(y, 8, 31));
}

class GatewayPairingCode {
  GatewayPairingCode(this.code, this.expiresAt);

  final String code;
  final DateTime expiresAt;
}

class GatewayGrant {
  GatewayGrant(this.gateway, this.token, this.expiresAt);

  final GatewayDevice gateway;
  final String token;
  final DateTime expiresAt;
}

class SmsService {
  SmsService(this.hub, {ActivationLimiter? pairingLimiter})
      : pairingLimiter = pairingLimiter ?? ActivationLimiter(clock: hub.now);

  final HubService hub;

  /// Eşleşme kodu denemelerini davet koduyla aynı kurallarla sınırlar.
  final ActivationLimiter pairingLimiter;

  /// Bellekte tutulur: kod yalnızca hub çalışırken ve kısa süre geçerlidir.
  GatewayPairingCode? _pairing;

  HubState get _state => hub.state;

  // ------------------------------------------------------------ telefonlar

  RosterMember _guardian(String classId, String personId) {
    final m = hub.roster(classId).roster.member(personId);
    if (m == null) throw HubError.notFound('kişi roster\'da yok');
    if (m.role != MemberRole.guardian) {
      throw HubError.badRequest(
          'telefon numarası yalnızca veli için kaydedilir');
    }
    return m;
  }

  /// Velinin numarasını kaydeder; maskeli hâlini döner.
  Future<String> setPhone(
    Account account,
    String classId,
    String personId,
    String raw,
  ) async {
    hub.requireTeacherOf(account, classId);
    _guardian(classId, personId);
    final phone = normalizePhone(raw);
    if (phone == null) {
      throw HubError(400, 'invalid_phone', 'telefon numarası geçersiz');
    }
    _state.contacts[contactKey(classId, personId)] = phone;
    await hub.saveState();
    return maskPhone(phone);
  }

  Future<void> deletePhone(
    Account account,
    String classId,
    String personId,
  ) async {
    hub.requireTeacherOf(account, classId);
    _guardian(classId, personId);
    _state.contacts.remove(contactKey(classId, personId));
    await hub.saveState();
  }

  /// Sınıftaki velilerin maskeli numaraları (kişi id → maske).
  Map<String, String> maskedPhones(Account account, String classId) {
    hub.requireTeacherOf(account, classId);
    final prefix = '$classId/';
    return {
      for (final e in _state.contacts.entries)
        if (e.key.startsWith(prefix))
          e.key.substring(prefix.length): maskPhone(e.value),
    };
  }

  // ------------------------------------------------------------- kuyruk

  /// Öğrencilerin SMS ile bilgilendirilen velileri için risk SMS'i taslakları.
  Future<Map<String, Object?>> createDrafts(
    Account account,
    String classId,
    List<String> studentIds, {
    Term? term,
  }) async {
    hub.requireTeacherOf(account, classId);
    if (studentIds.isEmpty) {
      throw HubError.badRequest('en az bir öğrenci seçilmeli');
    }
    final roster = hub.roster(classId).roster;
    final log = hub.classLog(classId);
    final now = hub.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final t = term ?? defaultTermFor(now);

    final created = <QueuedSms>[];
    final skipped = <Map<String, Object?>>[];
    void skip(String studentId, String? guardianId, String reason) =>
        skipped.add({
          'studentId': studentId,
          if (guardianId != null) 'guardianId': guardianId,
          'reason': reason,
        });

    for (final sid in studentIds.toSet()) {
      final student = roster.member(sid);
      if (student?.role != MemberRole.student) {
        throw HubError.badRequest('öğrenci roster\'da yok: $sid');
      }
      final guardians = [
        for (final g in roster.withRole(MemberRole.guardian))
          if (g.contactMode == ContactMode.sms &&
              g.linkedStudentIds.contains(sid))
            g,
      ];
      if (guardians.isEmpty) {
        skip(sid, null, SmsSkipReason.noSmsGuardian);
        continue;
      }
      final status = evaluateStudent(
        sid,
        riskInputsFromLog(log, sid, term: t, asOf: today),
      );
      for (final g in guardians) {
        if (!_state.contacts.containsKey(contactKey(classId, g.id))) {
          skip(sid, g.id, SmsSkipReason.noPhone);
          continue;
        }
        final waiting = _state.smsQueue.any(
          (q) =>
              q.draft.classId == classId &&
              q.draft.studentId == sid &&
              q.draft.guardianId == g.id &&
              q.draft.status == SmsStatus.awaitingApproval,
        );
        if (waiting) {
          skip(sid, g.id, SmsSkipReason.alreadyQueued);
          continue;
        }
        try {
          final draft = SmsPolicy.enqueue(
            log: log,
            id: 'sms-${_hex(randomBytes(6))}',
            studentId: sid,
            guardianId: g.id,
            text: buildRiskSms(
              RiskSmsInput(
                studentName: student!.displayName,
                absenceDays: status.inputs.absenceDays,
                overall: status.overall,
                localeCode: g.language,
              ),
            ),
            classId: classId,
            createdBy: account.id,
            createdAt: now,
            localeCode: g.language,
          );
          created.add(QueuedSms(draft));
        } on SmsConsentRequiredError {
          skip(sid, g.id, SmsSkipReason.noConsent);
        }
      }
    }
    _state.smsQueue.addAll(created);
    if (created.isNotEmpty) await hub.saveState();
    return {
      'created': [for (final q in created) _view(q)],
      'skipped': skipped,
    };
  }

  /// Sınıfın kuyruğu, en yeni önce.
  List<Map<String, Object?>> list(Account account, String classId) {
    hub.requireTeacherOf(account, classId);
    final items = [
      for (final q in _state.smsQueue)
        if (q.draft.classId == classId) q,
    ]..sort(
        (a, b) => (b.draft.createdAt ?? DateTime(0))
            .compareTo(a.draft.createdAt ?? DateTime(0)),
      );
    return [for (final q in items) _view(q)];
  }

  QueuedSms _find(Account account, String classId, String smsId) {
    hub.requireTeacherOf(account, classId);
    final q = _state.smsById(smsId);
    if (q == null || q.draft.classId != classId) {
      throw HubError.notFound('mesaj bulunamadı');
    }
    return q;
  }

  Future<Map<String, Object?>> _transition(
    QueuedSms q,
    SmsDraft Function(SmsDraft) change,
  ) async {
    try {
      q.draft = change(q.draft);
    } on StateError catch (e) {
      throw HubError(409, 'invalid_state', e.message);
    }
    await hub.saveState();
    return _view(q);
  }

  /// Öğretmen onayı. Rıza yeniden denetlenir; onay denetim izi için
  /// `sms_approval` olayı olarak sınıf günlüğüne yazılır.
  Future<Map<String, Object?>> approve(
    Account account,
    String classId,
    String smsId,
  ) async {
    final q = _find(account, classId, smsId);
    final log = hub.classLog(classId);
    try {
      q.draft = SmsPolicy.approve(
        q.draft,
        teacherId: account.id,
        log: log,
        at: hub.now(),
      );
    } on StateError catch (e) {
      throw HubError(409, 'invalid_state', e.message);
    } on SmsConsentRequiredError {
      throw HubError(409, 'no_consent', 'veli rızası yok');
    }
    await hub.saveState();
    await hub.appendHubEvent(classId, EventTypes.smsApproval, {
      'smsId': q.draft.id,
      'studentId': q.draft.studentId,
      'approvedBy': account.id,
    });
    return _view(q);
  }

  Future<Map<String, Object?>> cancel(
    Account account,
    String classId,
    String smsId,
  ) =>
      _transition(
        _find(account, classId, smsId),
        (d) => SmsPolicy.cancel(d, at: hub.now()),
      );

  Future<Map<String, Object?>> retry(
    Account account,
    String classId,
    String smsId,
  ) async {
    final q = _find(account, classId, smsId);
    q.leaseUntil = null;
    q.gatewayId = null;
    return _transition(q, SmsPolicy.retry);
  }

  Map<String, Object?> _view(QueuedSms q) {
    final d = q.draft;
    final phone = _state.contacts[contactKey(d.classId!, d.guardianId)];
    final length = measureSms(d.text);
    return {
      ...d.toJson(),
      'phone': phone == null ? null : maskPhone(phone),
      'length': {
        'encoding': length.encoding.name,
        'units': length.units,
        'segments': length.segments,
        'needsWarning': length.needsWarning,
      },
    };
  }

  // ------------------------------------------------------------ gateway

  /// Hub terminalindeki `gateway` komutu: yeni kod öncekini geçersiz kılar.
  GatewayPairingCode issuePairingCode() {
    final code = Random.secure().nextInt(100000000).toString().padLeft(8, '0');
    return _pairing =
        GatewayPairingCode(code, hub.now().add(gatewayPairingLifetime));
  }

  Future<GatewayGrant> pairGateway(
    String code,
    String deviceName, {
    required String clientIp,
  }) async {
    pairingLimiter.check(clientIp);
    final p = _pairing;
    final now = hub.now();
    if (p == null || !now.isBefore(p.expiresAt) || p.code != code.trim()) {
      pairingLimiter.fail(clientIp);
      throw HubError(
        400,
        'invalid_pairing_code',
        'eşleşme kodu geçersiz veya süresi dolmuş',
      );
    }
    pairingLimiter.succeed(clientIp);
    _pairing = null; // tek kullanımlık
    final name = deviceName.trim();
    final gateway = GatewayDevice(
      id: 'gw-${_hex(randomBytes(4))}',
      name: name.isEmpty
          ? 'SMS gateway'
          : name.substring(0, min(name.length, 60)),
      pairedAt: now,
    );
    _state.gateways.add(gateway);
    final (token, expiresAt) = await hub.auth.createGatewaySession(gateway.id);
    return GatewayGrant(gateway, token, expiresAt);
  }

  List<GatewayDevice> gateways() => List.of(_state.gateways);

  /// Gateway'i siler; belirteci hemen geçersiz olur, elindeki kiralar düşer.
  Future<void> removeGateway(String id) async {
    if (_state.gatewayById(id) == null) {
      throw HubError.notFound('gateway bulunamadı');
    }
    _state.gateways.removeWhere((g) => g.id == id);
    _state.sessions.removeWhere((s) => s.gatewayId == id);
    for (final q in _state.smsQueue) {
      if (q.gatewayId == id) {
        q
          ..gatewayId = null
          ..leaseUntil = null;
      }
    }
    await hub.saveState();
  }

  /// Teslimden hemen önceki denetim; sorun yoksa `null`.
  String? _deliveryProblem(SmsDraft d) {
    final classId = d.classId!;
    final roster = _state.rosters[classId]?.roster;
    final g = roster?.member(d.guardianId);
    if (roster?.member(d.studentId)?.role != MemberRole.student ||
        g == null ||
        g.contactMode != ContactMode.sms ||
        !g.linkedStudentIds.contains(d.studentId)) {
      return SmsStopReason.notInRoster;
    }
    if (!_state.contacts.containsKey(contactKey(classId, d.guardianId))) {
      return SmsStopReason.noPhone;
    }
    if (!SmsPolicy.mayDeliver(d, hub.classLog(classId))) {
      return smsCancelConsentWithdrawn;
    }
    return null;
  }

  /// Gateway'e gönderilecek mesajları verir ve kiralar. Yalnızca öğretmen
  /// onaylı (`pending`) mesajlar ve yalnızca rıza hâlâ varsa.
  Future<List<Map<String, Object?>>> gatewayQueue(String gatewayId) async {
    final now = hub.now();
    _state.gatewayById(gatewayId)?.lastSeenAt = now;
    final candidates = [
      for (final q in _state.smsQueue)
        if (q.draft.canSend &&
            (q.leaseUntil == null ||
                !now.isBefore(q.leaseUntil!) ||
                q.gatewayId == gatewayId))
          q,
    ]..sort(
        (a, b) => (a.draft.approvedAt ?? DateTime(0))
            .compareTo(b.draft.approvedAt ?? DateTime(0)),
      );
    final out = <Map<String, Object?>>[];
    for (final q in candidates) {
      if (out.length >= gatewayBatchSize) break;
      final problem = _deliveryProblem(q.draft);
      if (problem != null) {
        q
          ..draft = SmsPolicy.stop(q.draft, reason: problem, at: now)
          ..leaseUntil = null
          ..gatewayId = null;
        continue;
      }
      q
        ..leaseUntil = now.add(smsLeaseDuration)
        ..gatewayId = gatewayId;
      out.add({
        'id': q.draft.id,
        'phone':
            _state.contacts[contactKey(q.draft.classId!, q.draft.guardianId)],
        'text': q.draft.text,
      });
    }
    await hub.saveState();
    return out;
  }

  /// Gateway gönderim sonucunu bildirir. Aynı sonuç tekrar gelirse (yanıt
  /// kaybolup gateway yeniden denediyse) sessizce kabul edilir.
  Future<void> gatewayStatus(
    String gatewayId,
    String smsId,
    String status,
    String? reason,
  ) async {
    final q = _state.smsById(smsId);
    if (q == null) throw HubError.notFound('mesaj bulunamadı');
    final target = switch (status) {
      'sent' => SmsStatus.sent,
      'failed' => SmsStatus.failed,
      _ => throw HubError.badRequest('durum "sent" veya "failed" olmalı'),
    };
    if (q.draft.status == target && q.gatewayId == gatewayId) return;
    if (q.gatewayId != gatewayId || q.draft.status != SmsStatus.pending) {
      throw HubError(409, 'not_leased', 'bu mesaj bu gateway\'e verilmedi');
    }
    final now = hub.now();
    q.draft = target == SmsStatus.sent
        ? SmsPolicy.markSent(q.draft, at: now)
        : SmsPolicy.markFailed(
            q.draft,
            reason: reason != null && _reasonPattern.hasMatch(reason)
                ? reason
                : 'unknown',
            at: now,
          );
    q.leaseUntil = null;
    _state.gatewayById(gatewayId)?.lastSeenAt = now;
    await hub.saveState();
  }
}

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
