/// Sınıf üyeleri (öğretmen, ADR-035): öğrenci/veli ekleme ve çıkarma, davet
/// kodu, veli dili/iletişim tercihi ve SMS velisinin numarası. Hub uçlarıyla;
/// yalnızca çevrimiçi. Roster değişikliğinden sonra ekran eşitleme yapar: imzalı
/// yeni roster bu tarayıcıya iner (yerel kopya hub imzası olmadan değişmez).
library;

import 'package:lumen_core/lumen_core.dart';

import '../auth/web_access.dart';
import '../hub/web_hub_client.dart';
import '../storage/local_data.dart';

/// Tek seferlik gösterilen davet kodu (saklanmaz).
class InviteCode {
  const InviteCode(this.memberName, this.code, this.expiresAt);
  final String memberName;
  final String code;
  final DateTime expiresAt;
}

/// Hub isteği reddetti; [code] hub hata kodu (ör. `invalid_phone`).
class MemberRejected implements Exception {
  const MemberRejected(this.code);
  final String code;

  @override
  String toString() => 'MemberRejected($code)';
}

class ClassMembers {
  ClassMembers(this._access, this.classId);

  final WebAccess _access;
  final String classId;

  /// Öğrenci ekler; davet kodunu döndürür.
  Future<InviteCode?> addStudent(WebAccount a, String name) =>
      _add(a, {'role': 'student', 'displayName': name.trim()});

  /// Veli ekler. Uygulama velisine davet kodu döner; SMS velisine dönmez.
  /// SMS velisinde [phone] verilirse kaydedilir.
  Future<InviteCode?> addGuardian(
    WebAccount a, {
    required String name,
    required List<String> studentIds,
    required String language,
    required ContactMode contactMode,
    String? phone,
  }) async {
    final body = {
      'role': 'guardian',
      'displayName': name.trim(),
      'linkedStudentIds': studentIds,
      'language': language,
      'contactMode': contactMode.name,
    };
    return _call(a, (token) async {
      final r = await _access.client.addMember(token, classId, body);
      final id = (r['member']! as Map<String, Object?>)['id']! as String;
      if (contactMode == ContactMode.sms &&
          phone != null &&
          phone.trim().isNotEmpty) {
        await _access.client.setPhone(token, classId, id, phone.trim());
      }
      return _invite(name, r);
    });
  }

  Future<void> remove(WebAccount a, String personId) => _call(
    a,
    (token) => _access.client.removeMember(token, classId, personId),
  );

  Future<InviteCode> renewInvite(WebAccount a, RosterMember m) => _call(
    a,
    (token) async => _invite(
      m.displayName,
      await _access.client.renewInvite(token, classId, m.id),
    )!,
  );

  Future<void> updateGuardian(
    WebAccount a,
    String personId, {
    String? language,
    ContactMode? contactMode,
  }) => _call(
    a,
    (token) => _access.client.updateGuardian(token, classId, personId, {
      'language': ?language,
      'contactMode': ?contactMode?.name,
    }),
  );

  /// Maskeli numaralar; roster değişmez, eşitleme gerekmez.
  Future<Map<String, String>> phones(WebAccount a) =>
      _call(a, (token) => _access.client.phones(token, classId));

  Future<void> setPhone(WebAccount a, String personId, String phone) => _call(
    a,
    (token) => _access.client.setPhone(token, classId, personId, phone.trim()),
  );

  Future<void> deletePhone(WebAccount a, String personId) =>
      _call(a, (token) => _access.client.deletePhone(token, classId, personId));

  Future<InviteCode?> _add(WebAccount a, Map<String, Object?> body) => _call(
    a,
    (token) async => _invite(
      body['displayName']! as String,
      await _access.client.addMember(token, classId, body),
    ),
  );

  static InviteCode? _invite(String name, Map<String, Object?> r) {
    final code = r['inviteCode'] as String?;
    final expires = r['inviteExpiresAt'] as String?;
    if (code == null || expires == null) return null;
    return InviteCode(name.trim(), code, DateTime.parse(expires));
  }

  Future<T> _call<T>(WebAccount a, Future<T> Function(String token) f) async {
    final token = a.token;
    if (token == null || _access.tokenState(a) is TokenExpired) {
      throw SignInError(SignInProblem.invalidCredentials);
    }
    try {
      return await f(token);
    } on HubUnreachable catch (e) {
      throw SignInError(SignInProblem.unreachable, e);
    } on HubApiError catch (e) {
      if (e.status == 401) {
        throw SignInError(SignInProblem.invalidCredentials, e);
      }
      if (e.status == 403) throw SignInError(SignInProblem.notInRoster, e);
      throw MemberRejected(e.code);
    }
  }
}
