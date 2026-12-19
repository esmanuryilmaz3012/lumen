import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  final w = EventWriter(deviceId: 'ogretmen', now: () => 1);
  Event consent(bool granted) => w.create(EventTypes.consent, {
        'studentId': 's1',
        'guardianId': 'g1',
        'granted': granted,
      });

  SmsDraft draft(EventLog log) => SmsPolicy.enqueue(
        log: log,
        id: 'sms-1',
        studentId: 's1',
        guardianId: 'g1',
        text: 'metin',
        classId: 'c1',
        createdBy: 't1',
        createdAt: DateTime.utc(2026, 12, 20),
        localeCode: 'tr',
      );

  group('SMS durum makinesi (ADR-040)', () {
    test('onay → gönderildi', () {
      final log = EventLog([consent(true)]);
      final sent = SmsPolicy.markSent(
        SmsPolicy.approve(draft(log), teacherId: 't1', log: log),
      );
      expect(sent.status, SmsStatus.sent);
    });

    test('onaysız mesaj gönderildi/hatalı sayılamaz ve gönderilemez', () {
      final d = draft(EventLog([consent(true)]));
      expect(d.canSend, isFalse);
      expect(SmsPolicy.mayDeliver(d, EventLog([consent(true)])), isFalse);
      expect(() => SmsPolicy.markSent(d), throwsStateError);
      expect(() => SmsPolicy.markFailed(d, reason: 'x'), throwsStateError);
    });

    test('onay anında rıza yeniden denetlenir', () {
      final log = EventLog([consent(true)]);
      final d = draft(log);
      final withdrawn = EventLog([...log.events, consent(false)]);
      expect(
        () => SmsPolicy.approve(d, teacherId: 't1', log: withdrawn),
        throwsA(isA<SmsConsentRequiredError>()),
      );
    });

    test('onaydan sonra rıza geri çekilirse teslim edilmez ve iptal olur', () {
      final log = EventLog([consent(true)]);
      final approved = SmsPolicy.approve(draft(log), teacherId: 't1');
      expect(SmsPolicy.mayDeliver(approved, log), isTrue);
      final withdrawn = EventLog([...log.events, consent(false)]);
      expect(SmsPolicy.mayDeliver(approved, withdrawn), isFalse);
      final c = SmsPolicy.withdrawConsent(approved);
      expect(c.status, SmsStatus.cancelled);
      expect(c.failureReason, smsCancelConsentWithdrawn);
    });

    test('iptal yalnızca onay beklerken', () {
      final log = EventLog([consent(true)]);
      final d = draft(log);
      expect(SmsPolicy.cancel(d).status, SmsStatus.cancelled);
      final approved = SmsPolicy.approve(d, teacherId: 't1');
      expect(() => SmsPolicy.cancel(approved), throwsStateError);
    });

    test('hatalı mesaj yeniden denenir, onay korunur', () {
      final log = EventLog([consent(true)]);
      final failed = SmsPolicy.markFailed(
        SmsPolicy.approve(draft(log), teacherId: 't1'),
        reason: 'no_service',
        at: DateTime.utc(2026),
      );
      expect(failed.failureReason, 'no_service');
      final again = SmsPolicy.retry(failed);
      expect(again.status, SmsStatus.pending);
      expect(again.approvedBy, 't1');
      expect(again.failureReason, isNull);
      expect(again.finishedAt, isNull);
      expect(() => SmsPolicy.retry(again), throwsStateError);
    });

    test('JSON gidiş-dönüş', () {
      final log = EventLog([consent(true)]);
      final d = SmsPolicy.approve(
        draft(log),
        teacherId: 't1',
        at: DateTime.utc(2026, 12, 20, 9),
      );
      final back = SmsDraft.fromJson(d.toJson());
      expect(back.toJson(), d.toJson());
      expect(back.status, SmsStatus.pending);
      expect(back.approvedAt, DateTime.utc(2026, 12, 20, 9));
    });

    test('her durumun üç dilde adı var', () {
      for (final s in SmsStatus.values) {
        for (final l in supportedLocales) {
          final key = smsStatusKey(s.name);
          expect(translations[l.code]![key], isNotNull, reason: key);
        }
      }
    });
  });

  group('Telefon numarası', () {
    test('Türkiye yerel yazımları', () {
      for (final input in [
        '0532 123 45 67',
        '532-123-45-67',
        '+90 (532) 123 45 67',
        '0090 532 123 45 67',
      ]) {
        expect(normalizePhone(input), '+905321234567', reason: input);
      }
    });

    test('uluslararası', () {
      expect(normalizePhone('+49 1512 3456789'), '+4915123456789');
      expect(normalizePhone('00963 944 123 456'), '+963944123456');
    });

    test('geçersizler', () {
      for (final input in [
        '',
        'abc',
        '12345',
        '+90 532 123',
        '+0123456789',
        '0532 123 45 67 8'
      ]) {
        expect(normalizePhone(input), isNull, reason: input);
      }
    });

    test('maske yalnızca son iki haneyi gösterir', () {
      expect(maskPhone('+905321234567'), '+90 5** *** **67');
      expect(maskPhone('+4915123456789'), '+49 *********89');
      expect(maskPhone('+905321234567'), isNot(contains('123')));
    });
  });
}
