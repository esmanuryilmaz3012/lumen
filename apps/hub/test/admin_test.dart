/// Okul yöneticisinin (müdür) uçları: öğretmen listesi ve sınıfa öğretmen
/// atama (ADR-017).
library;

import 'package:test/test.dart';

import 'support.dart';

void main() {
  late TestHub hub;
  late String admin;
  late String teacher;
  late String classId;

  setUp(() async {
    hub = await TestHub.create();
    (teacher: teacher, classId: classId) = await hub.classWithTeacher();
    admin = await hub.api.login('mudur', 'admin-sifresi', '9876');
  });

  tearDown(() => hub.dispose());

  Future<String> newTeacher(String username) async {
    final (s, b) = await hub.api.call(
      'POST',
      '/api/v1/admin/teachers',
      token: admin,
      body: {
        'username': username,
        'displayName': 'Mehmet Öğretmen',
        'password': 'ogretmen-sifre',
        'pin': '5678',
      },
    );
    expect(s, 201, reason: '$b');
    return b['id']! as String;
  }

  test('yönetici öğretmenleri listeler; özetler dışarı çıkmaz', () async {
    await newTeacher('mehmet');
    final (s, b) = await hub.api.call(
      'GET',
      '/api/v1/admin/teachers',
      token: admin,
    );
    expect(s, 200);
    final list = (b['teachers']! as List).cast<Map<String, Object?>>();
    expect(list.map((t) => t['username']), unorderedEquals(['ayse', 'mehmet']));
    expect(list.every((t) => t['role'] == 'teacher'), isTrue);
    for (final t in list) {
      expect(t.keys, isNot(contains('passwordHash')));
      expect(t.keys, isNot(contains('pinHash')));
    }
    expect(
      (await hub.api.call('GET', '/api/v1/admin/teachers', token: teacher)).$1,
      403,
    );
  });

  test('alınmış kullanıcı adı 409 username_taken döner', () async {
    final (s, b) = await hub.api.call(
      'POST',
      '/api/v1/admin/teachers',
      token: admin,
      body: {
        'username': 'Ayse',
        'displayName': 'Başka Ayşe',
        'password': 'ogretmen-sifre',
        'pin': '1234',
      },
    );
    expect(s, 409);
    expect((b['error']! as Map)['code'], 'username_taken');
  });

  test('sınıfa öğretmen atanır; roster yeni sürümle imzalanır', () async {
    final id = await newTeacher('mehmet');
    final before = (await hub.api.call(
      'GET',
      '/api/v1/classes/$classId/roster',
      token: teacher,
    ))
        .$2;
    final v1 = (before['roster']! as Map)['version']! as int;

    final (s, b) = await hub.api.call(
      'POST',
      '/api/v1/classes/$classId/teachers',
      token: admin,
      body: {'teacherId': id},
    );
    expect(s, 200, reason: '$b');
    expect(b['teacherIds'], contains(id));

    // yeni öğretmen girer ve sınıfı görür
    final mehmet = await hub.api.login('mehmet', 'ogretmen-sifre', '5678');
    final (_, classes) = await hub.api.call(
      'GET',
      '/api/v1/classes',
      token: mehmet,
    );
    expect((classes['classes']! as List).single, containsPair('id', classId));
    final (rs, roster) = await hub.api.call(
      'GET',
      '/api/v1/classes/$classId/roster',
      token: mehmet,
    );
    expect(rs, 200);
    final r = roster['roster']! as Map;
    expect(r['version'], v1 + 1);
    expect(
      (r['members']! as List)
          .cast<Map<String, Object?>>()
          .where((m) => m['id'] == id)
          .single,
      containsPair('role', 'teacher'),
    );

    // ikinci kez atamak hiçbir şeyi değiştirmez
    await hub.api.call(
      'POST',
      '/api/v1/classes/$classId/teachers',
      token: admin,
      body: {'teacherId': id},
    );
    final again = (await hub.api.call(
      'GET',
      '/api/v1/classes/$classId/roster',
      token: mehmet,
    ))
        .$2;
    expect((again['roster']! as Map)['version'], v1 + 1);
  });

  test('atama yalnızca yönetici yapar; yönetici hesabı atanamaz', () async {
    final id = await newTeacher('mehmet');
    expect(
      (await hub.api.call(
        'POST',
        '/api/v1/classes/$classId/teachers',
        token: teacher,
        body: {'teacherId': id},
      ))
          .$1,
      403,
    );
    final (_, me) = await hub.api.call('GET', '/api/v1/me', token: admin);
    for (final (cid, tid, status) in [
      (classId, me['id']! as String, 400),
      (classId, 'yok', 400),
      ('sinif-yok', id, 404),
    ]) {
      expect(
        (await hub.api.call(
          'POST',
          '/api/v1/classes/$cid/teachers',
          token: admin,
          body: {'teacherId': tid},
        ))
            .$1,
        status,
        reason: '$cid $tid',
      );
    }
    // sınıf açarken de yönetici öğretmen olarak eklenemez
    expect(
      (await hub.api.call(
        'POST',
        '/api/v1/classes',
        token: admin,
        body: {
          'name': '4-B',
          'teacherIds': [me['id']],
        },
      ))
          .$1,
      400,
    );
  });
}
