/// SMS kuyruğu, gateway ve yapay zeka metinleri (Adım 8–9).
///
/// Sahibi: Ş bilgisayarı (bkz. CODEOWNERS). Bu alandaki yeni metinler
/// yalnızca bu dosyaya, üç dilde birden eklenir; `i18n_test.dart` denetler.
/// Adım 1–5'ten kalan `sms.` ve `ai.` anahtarları `keys.dart`'ta kalır; aynı
/// anahtar burada yeniden tanımlanırsa derleme hata verir.
library;

abstract final class SmsAiKeys {
  // SMS kuyruğu (Adım 8, ADR-040). Mobil (E) ve web (A) ekranları kullanır.
  static const queueTitle = 'sms.queue.title';
  static const queueEmpty = 'sms.queue.empty';
  static const approve = 'sms.action.approve';
  static const cancel = 'sms.action.cancel';
  static const retry = 'sms.action.retry';
  static const createForStudents = 'sms.action.create';

  /// Durum adı: `smsStatusKey(SmsStatus)` ile seçilir.
  static const statusAwaitingApproval = 'sms.status.awaitingApproval';
  static const statusPending = 'sms.status.pending';
  static const statusSent = 'sms.status.sent';
  static const statusFailed = 'sms.status.failed';
  static const statusCancelled = 'sms.status.cancelled';

  /// Kuyruğa alınmama nedenleri (hub `skipped[].reason` kodlarıyla aynı).
  static const skipNoConsent = 'sms.skip.no_consent';
  static const skipNoPhone = 'sms.skip.no_phone';
  static const skipNoSmsGuardian = 'sms.skip.no_sms_guardian';
  static const skipAlreadyQueued = 'sms.skip.already_queued';

  /// İptal/durdurma nedeni: `sms.cancelled.<kod>` (hub `failureReason`).
  static const cancelledConsentWithdrawn = 'sms.cancelled.consent_withdrawn';
  static const cancelledNotInRoster = 'sms.cancelled.not_in_roster';
  static const cancelledNoPhone = 'sms.cancelled.no_phone';
  static const failedReason = 'sms.failed.reason';

  static const phoneLabel = 'sms.phone.label';
  static const phoneInvalid = 'sms.phone.invalid';
  static const phoneSaved = 'sms.phone.saved';
  static const approvalNote = 'sms.approval.note';
}

/// SMS durumunun i18n anahtarı. Parametre `SmsStatus.name`'dir; böylece bu
/// dosya `sms/` paketine bağımlı olmaz.
String smsStatusKey(String statusName) => 'sms.status.$statusName';

const Map<String, String> smsAiTr = {
  'sms.queue.title': 'SMS kuyruğu',
  'sms.queue.empty': 'Kuyrukta mesaj yok.',
  'sms.action.approve': 'Onayla ve gönder',
  'sms.action.cancel': 'İptal et',
  'sms.action.retry': 'Yeniden dene',
  'sms.action.create': 'Veliye SMS hazırla',
  'sms.status.awaitingApproval': 'Onay bekliyor',
  'sms.status.pending': 'Gönderilmeyi bekliyor',
  'sms.status.sent': 'Gönderildi',
  'sms.status.failed': 'Hata',
  'sms.status.cancelled': 'İptal edildi',
  'sms.skip.no_consent': 'Veli rızası yok; SMS hazırlanmadı.',
  'sms.skip.no_phone': 'Velinin telefon numarası kayıtlı değil.',
  'sms.skip.no_sms_guardian': 'SMS ile bilgilendirilen veli yok.',
  'sms.skip.already_queued': 'Bu veli için onay bekleyen bir mesaj zaten var.',
  'sms.cancelled.consent_withdrawn':
      'Veli rızası geri çekildiği için gönderilmedi.',
  'sms.cancelled.not_in_roster':
      'Veli artık sınıf listesinde olmadığı için gönderilmedi.',
  'sms.cancelled.no_phone': 'Velinin numarası silindiği için gönderilmedi.',
  'sms.failed.reason': 'Gönderilemedi ({reason}).',
  'sms.phone.label': 'Veli telefon numarası',
  'sms.phone.invalid': 'Telefon numarası geçersiz. Örnek: 0532 123 45 67',
  'sms.phone.saved': 'Numara kaydedildi: {phone}',
  'sms.approval.note':
      'Onaylamadığınız hiçbir mesaj gönderilmez. Mesajda sağlık veya aile bilgisi bulunmaz.',
};

const Map<String, String> smsAiAr = {
  'sms.queue.title': 'قائمة الرسائل القصيرة',
  'sms.queue.empty': 'لا توجد رسائل في القائمة.',
  'sms.action.approve': 'وافِق وأرسِل',
  'sms.action.cancel': 'إلغاء',
  'sms.action.retry': 'إعادة المحاولة',
  'sms.action.create': 'إعداد رسالة لوليّ الأمر',
  'sms.status.awaitingApproval': 'بانتظار الموافقة',
  'sms.status.pending': 'بانتظار الإرسال',
  'sms.status.sent': 'أُرسلت',
  'sms.status.failed': 'خطأ',
  'sms.status.cancelled': 'أُلغيت',
  'sms.skip.no_consent': 'لا توجد موافقة من وليّ الأمر؛ لم تُعدّ الرسالة.',
  'sms.skip.no_phone': 'رقم هاتف وليّ الأمر غير مسجّل.',
  'sms.skip.no_sms_guardian':
      'لا يوجد وليّ أمر يتلقى الإشعارات بالرسائل القصيرة.',
  'sms.skip.already_queued':
      'توجد بالفعل رسالة بانتظار الموافقة لوليّ الأمر هذا.',
  'sms.cancelled.consent_withdrawn': 'لم تُرسل لأن وليّ الأمر سحب موافقته.',
  'sms.cancelled.not_in_roster':
      'لم تُرسل لأن وليّ الأمر لم يعد في قائمة الصف.',
  'sms.cancelled.no_phone': 'لم تُرسل لأن رقم وليّ الأمر حُذف.',
  'sms.failed.reason': 'تعذّر الإرسال ({reason}).',
  'sms.phone.label': 'رقم هاتف وليّ الأمر',
  'sms.phone.invalid': 'رقم الهاتف غير صالح. مثال: 0532 123 45 67',
  'sms.phone.saved': 'تم حفظ الرقم: {phone}',
  'sms.approval.note':
      'لا تُرسل أي رسالة دون موافقتك. لا تتضمن الرسالة معلومات صحية أو عائلية.',
};

const Map<String, String> smsAiEn = {
  'sms.queue.title': 'SMS queue',
  'sms.queue.empty': 'No messages in the queue.',
  'sms.action.approve': 'Approve and send',
  'sms.action.cancel': 'Cancel',
  'sms.action.retry': 'Retry',
  'sms.action.create': 'Prepare SMS for parent',
  'sms.status.awaitingApproval': 'Awaiting approval',
  'sms.status.pending': 'Waiting to be sent',
  'sms.status.sent': 'Sent',
  'sms.status.failed': 'Error',
  'sms.status.cancelled': 'Cancelled',
  'sms.skip.no_consent': 'No parent consent; no SMS was prepared.',
  'sms.skip.no_phone': 'The parent\'s phone number is not saved.',
  'sms.skip.no_sms_guardian': 'No parent is informed by SMS.',
  'sms.skip.already_queued':
      'A message for this parent is already awaiting approval.',
  'sms.cancelled.consent_withdrawn':
      'Not sent because the parent withdrew consent.',
  'sms.cancelled.not_in_roster':
      'Not sent because the parent is no longer on the class list.',
  'sms.cancelled.no_phone':
      'Not sent because the parent\'s number was deleted.',
  'sms.failed.reason': 'Could not be sent ({reason}).',
  'sms.phone.label': 'Parent phone number',
  'sms.phone.invalid': 'Invalid phone number. Example: 0532 123 45 67',
  'sms.phone.saved': 'Number saved: {phone}',
  'sms.approval.note':
      'No message is sent without your approval. Messages never contain health or family information.',
};
