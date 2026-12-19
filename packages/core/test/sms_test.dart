import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  group('SMS şablonu (§6)', () {
    test('Türkçe: risk hem renk adıyla hem kelimeyle', () {
      final text = buildRiskSms(
        const RiskSmsInput(
          studentName: 'Ahmet Yılmaz',
          absenceDays: 14,
          overall: Light.red,
          localeCode: 'tr',
        ),
      );
      expect(
        text,
        'Ahmet Yılmaz için dönem bilgisi: Devamsızlık 14 gün. '
        'Risk durumu: KIRMIZI (yüksek risk). Lütfen okulla görüşün.',
      );
    });

    test('Arapça ve İngilizce şablonlar', () {
      final ar = buildRiskSms(
        const RiskSmsInput(
          studentName: 'أحمد',
          absenceDays: 3,
          overall: Light.yellow,
          localeCode: 'ar',
        ),
      );
      expect(ar, contains('أصفر'));
      expect(ar, contains('خطر متوسط'));

      final en = buildRiskSms(
        const RiskSmsInput(
          studentName: 'Ahmet',
          absenceDays: 3,
          overall: Light.green,
          localeCode: 'en',
        ),
      );
      expect(en, contains('GREEN (low risk)'));
    });
  });

  group('SMS uzunluğu', () {
    test('düz İngilizce GSM-7: 160 sınırı', () {
      final l = measureSms('a' * 160);
      expect(l.encoding, SmsEncoding.gsm7);
      expect(l.segments, 1);
      expect(l.singleSegmentLimit, 160);
      expect(measureSms('a' * 161).segments, 2);
    });

    test('GSM uzantı karakterleri iki birim sayılır', () {
      expect(measureSms('€').units, 2);
    });

    test('Türkçe karakter UCS-2\'ye düşürür: 70 sınırı', () {
      final l = measureSms('ı${'a' * 69}');
      expect(l.encoding, SmsEncoding.ucs2);
      expect(l.units, 70);
      expect(l.segments, 1);
      expect(l.needsWarning, isFalse);
      expect(measureSms('ş${'a' * 70}').segments, 2);
    });

    test('Arapça UCS-2', () {
      expect(measureSms('مرحبا').encoding, SmsEncoding.ucs2);
    });

    test('çok parçalı UCS-2: 67 birimlik parçalar', () {
      expect(measureSms('ğ' * 134).segments, 2);
      expect(measureSms('ğ' * 135).segments, 3);
    });

    test('spesifikasyondaki örnek mesaj iki parça olur ve uyarı verir', () {
      final text = buildRiskSms(
        const RiskSmsInput(
          studentName: 'Ahmet Yılmaz',
          absenceDays: 14,
          overall: Light.red,
          localeCode: 'tr',
        ),
      );
      final l = measureSms(text);
      expect(l.encoding, SmsEncoding.ucs2);
      expect(l.segments, 2);
      expect(l.needsWarning, isTrue);
    });
  });

  group('SMS kuyruğu kuralları', () {
    final w = EventWriter(deviceId: 'ogretmen', now: () => 1);

    test('veli rızası yoksa kuyruğa girilemez', () {
      expect(
        () => SmsPolicy.enqueue(
          log: EventLog(),
          id: 'sms-1',
          studentId: 's1',
          guardianId: 'g1',
          text: 'x',
        ),
        throwsA(isA<SmsConsentRequiredError>()),
      );
    });

    test('rıza geri çekilirse yine girilemez (son olay kazanır)', () {
      final log = EventLog([
        w.create(EventTypes.consent, {
          'studentId': 's1',
          'guardianId': 'g1',
          'granted': true,
        }),
        w.create(EventTypes.consent, {
          'studentId': 's1',
          'guardianId': 'g1',
          'granted': false,
        }),
      ]);
      expect(hasGuardianConsent(log, 's1', 'g1'), isFalse);
    });

    test('rıza varsa taslak oluşur ama öğretmen onayı olmadan gönderilemez',
        () {
      final log = EventLog([
        w.create(EventTypes.consent, {
          'studentId': 's1',
          'guardianId': 'g1',
          'granted': true,
        }),
      ]);
      final draft = SmsPolicy.enqueue(
        log: log,
        id: 'sms-1',
        studentId: 's1',
        guardianId: 'g1',
        text: 'x',
      );
      expect(draft.status, SmsStatus.awaitingApproval);
      expect(draft.canSend, isFalse);

      final approved = SmsPolicy.approve(draft, teacherId: 't1');
      expect(approved.canSend, isTrue);
      expect(approved.approvedBy, 't1');
      expect(
        () => SmsPolicy.approve(approved, teacherId: 't1'),
        throwsStateError,
      );
    });
  });
}
