// Arayüzden bağımsız birimler: toplu yoklama, şifreli depo.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_web/src/attendance_sheet.dart';
import 'package:lumen_web/src/storage/kv_store.dart';
import 'package:lumen_web/src/storage/local_data.dart';

void main() {
  group('toplu yoklama', () {
    Event att(String id, String student, String day, String status, int ms) =>
        Event(
          id: id,
          deviceId: 'd',
          hlc: Hlc(ms, 0, 'd'),
          type: EventTypes.attendance,
          data: {'studentId': student, 'date': day, 'status': status},
        );

    test('yalnızca değişen ve seçilmiş satırlar olay olur', () {
      final saved = {'a': AttendanceStatus.present, 'b': null, 'c': null};
      final edited = {
        'a': AttendanceStatus.present,
        'b': AttendanceStatus.absent,
        'c': null,
      };
      final items = attendanceChanges(saved, edited, '2026-12-21');
      expect(items, hasLength(1));
      expect(items.single.$2, {
        'studentId': 'b',
        'date': '2026-12-21',
        'status': 'absent',
      });
    });

    test('tümü geldi', () {
      expect(allPresent(['a', 'b']).values.toSet(), {AttendanceStatus.present});
    });

    test('geçen haftadan kopyala; kaydı olmayan seçim korunur', () {
      final log = EventLog([
        att('1', 'a', '2026-12-14', 'absent', 1),
        att('2', 'a', '2026-12-14', 'present', 2), // son HLC kazanır
        att('3', 'b', '2026-12-14', 'absent', 3),
      ]);
      final out = copyFromLastWeek(log, {
        'a': null,
        'b': AttendanceStatus.present,
        'c': AttendanceStatus.absent,
      }, '2026-12-21');
      expect(out, {
        'a': AttendanceStatus.present,
        'b': AttendanceStatus.absent,
        'c': AttendanceStatus.absent,
      });
    });
  });

  group('şifreli depo (ADR-030)', () {
    test('değer şifreli durur ve geri okunur', () async {
      final raw = MemoryStore();
      final store = EncryptedStore(raw, await DartAesCipher.random());
      await store.write('class:x', {'ad': 'Zeynep'});
      expect(raw.raw['class:x'], isNot(contains('Zeynep')));
      expect(
        utf8.decode(base64Decode(raw.raw['class:x']!), allowMalformed: true),
        isNot(contains('Zeynep')),
      );
      expect(await store.read('class:x'), {'ad': 'Zeynep'});
    });

    test('kayıt başka anahtarın yerine konursa açılmaz', () async {
      final raw = MemoryStore();
      final store = EncryptedStore(raw, await DartAesCipher.random());
      await store.write('a', 1);
      await raw.put('b', raw.raw['a']!);
      await expectLater(store.read('b'), throwsA(isA<StoreDecryptError>()));
    });

    test('anahtar kaybolursa yerel veri silinir ve yeniden başlanır', () async {
      final raw = MemoryStore();
      final first = await LocalData.open(
        EncryptedStore(raw, await DartAesCipher.random()),
      );
      final id = first.deviceId;
      final second = await LocalData.open(
        EncryptedStore(raw, await DartAesCipher.random()),
      );
      expect(second.wipedOnOpen, isTrue);
      expect(second.deviceId, isNot(id));
      expect(second.accounts, isEmpty);
    });
  });
}
