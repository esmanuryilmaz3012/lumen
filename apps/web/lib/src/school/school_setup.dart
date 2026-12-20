/// Okul kurulumu (müdür, ADR-035): öğretmen hesapları, sınıflar ve sınıfa
/// öğretmen atama. Var olan hub uçlarıyla (ADR-017); yalnızca çevrimiçi.
/// Öğrenci bilgisi burada görünmez.
library;

import '../auth/web_access.dart';
import '../hub/web_hub_client.dart';

/// Hub'daki hesap kurallarının aynısı (ADR-014; mobil `admin_session.dart`).
/// Hata metni dile göre gösterilebilsin diye tarayıcıda da denetlenir.
final _usernamePattern = RegExp(r'^[a-z0-9._-]{3,32}$');

bool isValidUsername(String u) =>
    _usernamePattern.hasMatch(u.trim().toLowerCase());

bool isValidPassword(String p) => p.length >= 8;

enum SetupProblem { usernameTaken, invalid, sessionEnded, unreachable }

class SetupError implements Exception {
  const SetupError(this.problem, [this.cause]);
  final SetupProblem problem;
  final Object? cause;

  @override
  String toString() => 'SetupError($problem, $cause)';
}

class TeacherInfo {
  const TeacherInfo(this.id, this.username, this.displayName);

  factory TeacherInfo.fromJson(Map<String, Object?> j) => TeacherInfo(
    j['id']! as String,
    j['username'] as String? ?? '',
    j['displayName']! as String,
  );

  final String id;
  final String username;
  final String displayName;
}

class SchoolClass {
  const SchoolClass(this.id, this.name, this.teacherIds);

  factory SchoolClass.fromJson(Map<String, Object?> j) =>
      SchoolClass(j['id']! as String, j['name']! as String, [
        for (final t in j['teacherIds'] as List<Object?>? ?? const [])
          t! as String,
      ]);

  final String id;
  final String name;
  final List<String> teacherIds;
}

class SchoolSetup {
  SchoolSetup(this._client, this._session);

  final WebHubClient _client;
  final AdminToken _session;

  String get _t => _session.token;

  Future<List<TeacherInfo>> teachers() => _call(
    () async => [
      for (final t in await _client.adminTeachers(_t)) TeacherInfo.fromJson(t),
    ]..sort((a, b) => a.displayName.compareTo(b.displayName)),
  );

  /// Admin için hub tüm sınıfları döndürür.
  Future<List<SchoolClass>> classes() => _call(
    () async =>
        [for (final c in await _client.classes(_t)) SchoolClass.fromJson(c)]
          ..sort((a, b) => a.name.compareTo(b.name)),
  );

  Future<TeacherInfo> createTeacher({
    required String username,
    required String displayName,
    required String password,
    required String pin,
  }) => _call(
    () async => TeacherInfo.fromJson(
      await _client.adminCreateTeacher(
        _t,
        username: username.trim().toLowerCase(),
        displayName: displayName.trim(),
        password: password,
        pin: pin,
      ),
    ),
  );

  Future<SchoolClass> createClass(String name, List<String> teacherIds) =>
      _call(
        () async => SchoolClass.fromJson(
          await _client.createClass(_t, name.trim(), teacherIds),
        ),
      );

  Future<SchoolClass> addTeacher(String classId, String teacherId) => _call(
    () async => SchoolClass.fromJson(
      await _client.addClassTeacher(_t, classId, teacherId),
    ),
  );

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on HubUnreachable catch (e) {
      throw SetupError(SetupProblem.unreachable, e);
    } on HubApiError catch (e) {
      if (e.status == 401 || e.status == 403) {
        throw SetupError(SetupProblem.sessionEnded, e);
      }
      if (e.code == 'username_taken') {
        throw SetupError(SetupProblem.usernameTaken, e);
      }
      throw SetupError(SetupProblem.invalid, e);
    }
  }
}
