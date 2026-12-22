/// Sahte okul verisi (A-2). Tüm adlar ve telefon numaraları uydurmadır.
///
/// [generateSchool] sabit tohumla aynı okulu üretir (her çalıştırmada aynı
/// veri); [seedHub] bunu hub'ın kendi kütüphanesiyle yeni bir hub'a yazar.
/// Öğrenciler dört örüntüden birine uyar; böylece her risk rengi ve trend
/// düzeltmesi ekranda görünür:
///
/// - `green`: az devamsızlık, iyi notlar, düzenli görüşme;
/// - `yellow`: orta devamsızlık ve notlar, az görüşme;
/// - `red`: çok devamsızlık, düşük notlar, neredeyse hiç görüşme;
/// - `trend`: dönem iyi geçmiş, ama son iki haftada devamsızlık artmış ve
///   son sınav öncekilerin ortalamasından belirgin düşük (trend +1).
library;

import 'dart:math';

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/hub.dart';

enum Profile { green, yellow, red, trend }

class SeedGuardian {
  SeedGuardian(this.name, this.language, this.phone, this.consent);
  final String name;
  final String language;

  /// `null`: uygulama tercihli. Doluysa "SMS ile bilgilendir" tercihli.
  final String? phone;

  /// SMS rızası verdi mi? (Rızasız veli SMS kuyruğuna girmez.)
  final bool consent;
}

class SeedStudent {
  SeedStudent(this.name, this.profile, this.guardian);
  final String name;
  final Profile profile;
  final SeedGuardian guardian;

  /// Kurulumda dolar.
  String? id;
  String? guardianId;
}

class SeedClass {
  SeedClass(this.name, this.teacherUsername, this.teacherName, this.students);
  final String name;
  final String teacherUsername;
  final String teacherName;
  final List<SeedStudent> students;

  /// Kurulumda dolar.
  String? id;
}

class SeedSchool {
  SeedSchool(this.name, this.classes, this.today);
  final String name;
  final List<SeedClass> classes;
  final DateTime today;
}

const schoolName = 'Lumen Deneme Ortaokulu';
const adminUsername = 'mudur';
const adminDisplayName = 'Okul Müdürü (deneme)';

/// `--demo` kurulumunun herkese açık giriş bilgileri. README'de yazar; gizli
/// değildir ve gerçek okulda kullanılmaz (ADR-033).
const demoPassphrase = 'demo-anahtar-deposu-parolasi';
const demoAdminPassword = 'admin-sifresi';
const demoAdminPin = '9876';
const demoTeacherPassword = 'ogretmen-sifre';
const demoTeacherPin = '1234';

/// Demo davet kodları: kod → (öğrencinin adı, kod velisi için mi).
const demoInvites = <String, (String, bool)>{
  '510001': ('Aylin Koç', false),
  '510002': ('Eren Yazıcı', false),
  '520001': ('Emir Bulut', false),
  '520002': ('Selin Ilgaz', false),
  '510011': ('Umut Güneş', true),
  '510012': ('Ozan Sarı', true),
  '520011': ('Aylin Erdem', true),
  '520012': ('Nehir Işık', true),
};

const _first = [
  'Ada',
  'Ahmet',
  'Arda',
  'Asel',
  'Aylin',
  'Baran',
  'Berk',
  'Beril',
  'Can',
  'Cansu',
  'Defne',
  'Deniz',
  'Doruk',
  'Ece',
  'Efe',
  'Ela',
  'Emir',
  'Eren',
  'Esila',
  'Hira',
  'Irmak',
  'Kaan',
  'Kerem',
  'Lina',
  'Mira',
  'Nehir',
  'Ozan',
  'Öykü',
  'Poyraz',
  'Rüzgar',
  'Selin',
  'Su',
  'Talha',
  'Tuna',
  'Umut',
  'Yağız',
  'Yusuf',
  'Zehra',
  'Zeynep',
  'Ömer',
];
const _last = [
  'Akın',
  'Altun',
  'Aras',
  'Bulut',
  'Çınar',
  'Demirci',
  'Doğan',
  'Erdem',
  'Ergin',
  'Gök',
  'Güneş',
  'Ilgaz',
  'Işık',
  'Karaca',
  'Kaya',
  'Keskin',
  'Koç',
  'Kurt',
  'Önal',
  'Özkan',
  'Sarı',
  'Sezer',
  'Soylu',
  'Şen',
  'Tan',
  'Taş',
  'Toprak',
  'Uçar',
  'Yalın',
  'Yazıcı',
];
const _guardianFirst = [
  'Ayşe',
  'Fatma',
  'Hatice',
  'Emine',
  'Mehmet',
  'Mustafa',
  'Hasan',
  'Hüseyin',
  'Leyla',
  'Murat',
  'Sibel',
  'Serkan',
  'Gül',
  'Okan',
  'Nur',
  'Volkan',
];
// Arapça konuşan veliler (SMS metni Arapça gider, ADR-012).
const _arabicGuardianFirst = ['Amal', 'Huda', 'Khalid', 'Rania', 'Samir'];

/// Profillerin sırası: her sınıfta 25 öğrenci → 10 yeşil, 6 sarı, 5 kırmızı,
/// 4 trend.
final _profiles = [
  ...[for (var i = 0; i < 10; i++) Profile.green],
  ...[for (var i = 0; i < 6; i++) Profile.yellow],
  ...[for (var i = 0; i < 5; i++) Profile.red],
  ...[for (var i = 0; i < 4; i++) Profile.trend],
];

/// Okulu üretir. [today]: verinin biteceği gün (dönemi `termFor` seçer).
SeedSchool generateSchool({required DateTime today, int seed = 2026}) {
  final r = Random(seed);
  final used = <String>{};
  String uniqueName() {
    while (true) {
      final n = '${_first[r.nextInt(_first.length)]} '
          '${_last[r.nextInt(_last.length)]}';
      if (used.add(n)) return n;
    }
  }

  var phoneNo = 0;
  SeedClass makeClass(String name, String user, String teacher) {
    final profiles = [..._profiles]..shuffle(r);
    return SeedClass(name, user, teacher, [
      for (final p in profiles)
        () {
          final student = uniqueName();
          final surname = student.split(' ').last;
          final arabic = r.nextInt(6) == 0;
          final sms = r.nextInt(10) < 4;
          final first = arabic
              ? _arabicGuardianFirst[r.nextInt(_arabicGuardianFirst.length)]
              : _guardianFirst[r.nextInt(_guardianFirst.length)];
          // Uydurma numara: 0500 operatöre ayrılmamış bir önektir.
          final phone = sms
              ? '0500 000 ${(phoneNo ~/ 100).toString().padLeft(2, '0')} '
                  '${(phoneNo++ % 100).toString().padLeft(2, '0')}'
              : null;
          return SeedStudent(
            student,
            p,
            SeedGuardian(
              '$first $surname',
              arabic ? 'ar' : 'tr',
              phone,
              // SMS tercihli velilerin çoğu rıza vermiş; birkaçı vermemiş.
              sms && r.nextInt(5) != 0,
            ),
          );
        }(),
    ]);
  }

  return SeedSchool(
    schoolName,
    [
      makeClass('5-A', 'ogretmen1', 'Deniz Aydın (deneme)'),
      makeClass('5-B', 'ogretmen2', 'Kerem Çelik (deneme)'),
    ],
    DateTime.utc(today.year, today.month, today.day),
  );
}

/// Dönem başından [SeedSchool.today]'den önceki güne kadar okul günleri.
List<DateTime> schoolDays(SeedSchool s) {
  final term = termFor(s.today);
  final days = <DateTime>[];
  for (var d = term.start;
      d.isBefore(s.today);
      d = d.add(const Duration(days: 1))) {
    if (d.weekday <= DateTime.friday) days.add(d);
  }
  return days;
}

/// Bir sınıfın olayları (öğrenci ve veli kimlikleri dolu olmalı).
List<Event> classEvents(SeedSchool s, SeedClass c, {int seed = 2026}) {
  final r = Random(seed + c.name.codeUnits.fold(0, (a, b) => a * 31 + b));
  final w = EventWriter(
    deviceId: 'seed-${c.name}',
    now: () => s.today.millisecondsSinceEpoch,
  );
  final days = schoolDays(s);
  final events = <Event>[];
  if (days.isEmpty) return events;
  final recent = s.today.subtract(const Duration(days: 14));

  for (final st in c.students) {
    final sid = st.id!;
    // Devamsızlık: profile göre gün sayısı; trend öğrencide son iki haftada.
    final target = switch (st.profile) {
      Profile.green => 2 + r.nextInt(4),
      Profile.yellow => 12 + r.nextInt(6),
      Profile.red => 22 + r.nextInt(8),
      Profile.trend => 6,
    };
    final pool = st.profile == Profile.trend
        ? [
            for (final d in days)
              if (!d.isBefore(recent)) d
          ]
        : [...days];
    pool.shuffle(r);
    final absent = pool.take(min(target, pool.length)).toSet();
    for (final d in days) {
      events.add(w.create(EventTypes.attendance, {
        'studentId': sid,
        'date': formatDay(d),
        'status': absent.contains(d) ? 'absent' : 'present',
      }));
    }

    // Dört sınav, dönem içine eşit aralıklarla.
    final scores = switch (st.profile) {
      Profile.green => [for (var i = 0; i < 4; i++) 78 + r.nextInt(20)],
      Profile.yellow => [for (var i = 0; i < 4; i++) 52 + r.nextInt(20)],
      Profile.red => [for (var i = 0; i < 4; i++) 25 + r.nextInt(22)],
      Profile.trend => [
          86 + r.nextInt(8),
          84 + r.nextInt(8),
          82 + r.nextInt(8),
          58 + r.nextInt(6)
        ],
    };
    for (var i = 0; i < 4; i++) {
      final day = days[((i + 1) * days.length ~/ 5).clamp(0, days.length - 1)];
      events.add(w.create(EventTypes.examResult, {
        'studentId': sid,
        'examId': 'exam-seed-${c.name}-${i + 1}',
        'title': '${i + 1}. Yazılı',
        'date': formatDay(day),
        'score': scores[i],
        'maxScore': 100,
      }));
    }

    // Veli görüşmeleri.
    final meetings = switch (st.profile) {
      Profile.green || Profile.trend => 10 + r.nextInt(3),
      Profile.yellow => 5 + r.nextInt(4),
      Profile.red => r.nextInt(3),
    };
    final mdays = [...days]..shuffle(r);
    for (final d in mdays.take(min(meetings, mdays.length))) {
      events.add(w.create(EventTypes.meeting, {
        'studentId': sid,
        'date': formatDay(d),
      }));
    }

    // SMS rızası (ADR-041): yalnızca veli verdiyse.
    if (st.guardian.consent) {
      events.add(w.create(EventTypes.consent, {
        'studentId': sid,
        'guardianId': st.guardianId,
        'granted': true,
      }));
    }
  }
  return events;
}

/// Özet.
class SeedSummary {
  SeedSummary(this.classes, this.students, this.guardians, this.events);
  final int classes;
  final int students;
  final int guardians;
  final int events;
}

/// [school]'u açık hub'a yazar: öğretmenler, sınıflar, öğrenciler, veliler,
/// SMS numaraları ve olaylar. Parola ve PIN çağırandan gelir; hiçbir yere
/// yazılmaz.
Future<SeedSummary> seedHub(
  HubRuntime hub,
  SeedSchool school, {
  required String teacherPassword,
  required String teacherPin,
}) async {
  final s = hub.service;
  var students = 0;
  var guardians = 0;
  var events = 0;
  for (final c in school.classes) {
    final teacher = await s.createTeacher(
      username: c.teacherUsername,
      displayName: c.teacherName,
      password: teacherPassword,
      pin: teacherPin,
    );
    final info = await s.createClass(c.name, [teacher.id]);
    c.id = info.id;
    for (final st in c.students) {
      st.id = (await s.addMember(c.id!, {
        'role': 'student',
        'displayName': st.name,
      }))
          .member
          .id;
      students++;
      final g = st.guardian;
      st.guardianId = (await s.addMember(c.id!, {
        'role': 'guardian',
        'displayName': g.name,
        'language': g.language,
        'contactMode': g.phone == null ? 'app' : 'sms',
        'linkedStudentIds': [st.id],
      }))
          .member
          .id;
      guardians++;
      if (g.phone != null) {
        await hub.sms.setPhone(teacher, c.id!, st.guardianId!, g.phone!);
      }
    }
  }
  // Hub her olayı tek tek diske işler (ADR-013), bu yüzden uzun sürer. Her
  // sınıfın günlüğü ayrı dosyadır; sınıflar aynı anda yazılır.
  await Future.wait([
    for (final c in school.classes)
      () {
        final list = classEvents(school, c);
        events += list.length;
        return s.appendEvents(c.id!, list);
      }(),
  ]);
  return SeedSummary(school.classes.length, students, guardians, events);
}

/// [demoInvites] kodlarını [seedHub] ile doldurulmuş hub'da açar. Kodlar her
/// davet gibi tek kullanımlıktır ve `inviteLifetime` sonunda biter.
Future<void> openDemoInvites(HubRuntime hub, SeedSchool school) async {
  for (final MapEntry(key: code, value: (name, forGuardian))
      in demoInvites.entries) {
    for (final c in school.classes) {
      for (final s in c.students.where((s) => s.name == name)) {
        await hub.service.renewInvite(
          c.id!,
          forGuardian ? s.guardianId! : s.id!,
          demoCode: code,
        );
      }
    }
  }
}
