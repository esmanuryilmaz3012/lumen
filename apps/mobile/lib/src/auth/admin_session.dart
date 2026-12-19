/// Okul yöneticisinin (müdür) açık oturumu (ADR-017).
///
/// Yönetici öğretmen hesabı açar, sınıf açar ve sınıfa öğretmen atar. Öğrenci
/// ve veli verisini görmez (ADR-010). Oturum yalnızca hub'a bağlıyken çalışır
/// ve cihaza hiçbir şey yazmaz; belirteç bu nesnenin belleğinde durur ve
/// [close] ile hub'da da geçersiz kılınır.
library;

import '../hub/hub_client.dart';

enum AdminProblem {
  /// Kullanıcı adı başka bir hesapta.
  usernameTaken,

  /// Hub isteği reddetti (girdi kurala uymuyor).
  invalid,

  /// Oturum hub'da sona ermiş; yeniden giriş gerekir.
  sessionEnded,

  /// Hub'a ulaşılamadı.
  unreachable,
}

class AdminError implements Exception {
  AdminError(this.problem, [this.detail]);
  final AdminProblem problem;
  final Object? detail;
  @override
  String toString() => 'AdminError($problem, $detail)';
}

class TeacherInfo {
  const TeacherInfo({
    required this.id,
    required this.username,
    required this.displayName,
  });

  factory TeacherInfo.fromJson(Map<String, Object?> j) => TeacherInfo(
    id: j['id']! as String,
    username: j['username']! as String,
    displayName: j['displayName']! as String,
  );

  final String id;
  final String username;
  final String displayName;
}

class ClassSummary {
  const ClassSummary({
    required this.id,
    required this.name,
    required this.teacherIds,
  });

  factory ClassSummary.fromJson(Map<String, Object?> j) => ClassSummary(
    id: j['id']! as String,
    name: j['name']! as String,
    teacherIds: [
      for (final t in j['teacherIds']! as List<Object?>) t! as String,
    ],
  );

  final String id;
  final String name;
  final List<String> teacherIds;
}

// Hub'daki hesap kurallarının aynısı (ADR-014); hata mesajı dile göre
// gösterilebilsin diye cihazda da denetlenir.
final _usernamePattern = RegExp(r'^[a-z0-9._-]{3,32}$');

bool isValidUsername(String u) =>
    _usernamePattern.hasMatch(u.trim().toLowerCase());

bool isValidPassword(String p) => p.length >= 8;

class AdminSession {
  AdminSession(this._client, this._token, {required this.displayName});

  final HubClient _client;
  final String _token;
  final String displayName;
  bool _closed = false;

  Future<List<TeacherInfo>> teachers() => _call(() async {
    final list = await _client.adminTeachers(_token);
    return [for (final t in list) TeacherInfo.fromJson(t)]
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
  });

  Future<TeacherInfo> createTeacher({
    required String username,
    required String displayName,
    required String password,
    required String pin,
  }) => _call(
    () async => TeacherInfo.fromJson(
      await _client.createTeacher(
        _token,
        username: username.trim().toLowerCase(),
        displayName: displayName.trim(),
        password: password,
        pin: pin,
      ),
    ),
  );

  Future<List<ClassSummary>> classes() => _call(() async {
    final list = await _client.classes(_token);
    return [for (final c in list) ClassSummary.fromJson(c)]
      ..sort((a, b) => a.name.compareTo(b.name));
  });

  Future<ClassSummary> createClass(String name, List<String> teacherIds) =>
      _call(
        () async => ClassSummary.fromJson(
          await _client.createClass(_token, name.trim(), teacherIds),
        ),
      );

  Future<ClassSummary> addTeacher(String classId, String teacherId) => _call(
    () async => ClassSummary.fromJson(
      await _client.addClassTeacher(_token, classId, teacherId),
    ),
  );

  /// Çıkış: belirteç hub'da geçersiz kılınır (ulaşılamazsa süresi dolunca).
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await _client.logout(_token);
    } on Object {
      // Çıkış her durumda cihazda tamamlanır.
    } finally {
      _client.close();
    }
  }

  Future<T> _call<T>(Future<T> Function() f) async {
    if (_closed) throw AdminError(AdminProblem.sessionEnded);
    try {
      return await f();
    } on HubApiError catch (e) {
      throw AdminError(switch (e.code) {
        'username_taken' => AdminProblem.usernameTaken,
        _ when e.status == 401 || e.status == 403 => AdminProblem.sessionEnded,
        _ => AdminProblem.invalid,
      }, e);
    } on HubUnreachable catch (e) {
      throw AdminError(AdminProblem.unreachable, e);
    }
  }
}
