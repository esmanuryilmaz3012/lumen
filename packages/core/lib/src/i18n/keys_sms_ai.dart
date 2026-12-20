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

  // SMS gateway uygulaması (apps/sms_gateway, ADR-041).
  static const gatewayTitle = 'gateway.title';
  static const gatewayIntro = 'gateway.intro';
  static const gatewayPairScan = 'gateway.pair.scan';
  static const gatewayPairHint = 'gateway.pair.hint';
  static const gatewayPairManual = 'gateway.pair.manual';
  static const gatewayPairAddress = 'gateway.pair.address';
  static const gatewayPairFingerprint = 'gateway.pair.fingerprint';
  static const gatewayPairCode = 'gateway.pair.code';
  static const gatewayPairSubmit = 'gateway.pair.submit';
  static const gatewayPairWorking = 'gateway.pair.working';
  static const gatewayErrorInvalidCode = 'gateway.error.invalid_code';
  static const gatewayErrorUnreachable = 'gateway.error.unreachable';
  static const gatewayErrorFingerprint = 'gateway.error.fingerprint';
  static const gatewayErrorRejected = 'gateway.error.rejected';
  static const gatewayErrorTooMany = 'gateway.error.too_many';
  static const gatewayStatusConnected = 'gateway.status.connected';
  static const gatewayStatusOffline = 'gateway.status.offline';
  static const gatewayStatusUnpaired = 'gateway.status.unpaired';
  static const gatewayStatusLastCheck = 'gateway.status.last_check';
  static const gatewayStatusSent = 'gateway.status.sent';
  static const gatewayStatusFailed = 'gateway.status.failed';
  static const gatewayStatusRecent = 'gateway.status.recent';
  static const gatewayStatusNone = 'gateway.status.none';
  static const gatewayStatusKeepOpen = 'gateway.status.keep_open';
  static const gatewayPermissionNeeded = 'gateway.permission.needed';
  static const gatewayPermissionGrant = 'gateway.permission.grant';
  static const gatewayUnpair = 'gateway.unpair';
  static const gatewayUnpairConfirm = 'gateway.unpair.confirm';
  static const gatewayConfirmYes = 'gateway.confirm.yes';
  static const gatewayConfirmNo = 'gateway.confirm.no';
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
  'gateway.title': 'Lumen SMS Gateway',
  'gateway.intro':
      'Bu telefon okulun SMS gateway\'idir: öğretmenin onayladığı mesajları velilere gönderir.',
  'gateway.pair.scan': 'Hub QR kodunu tara',
  'gateway.pair.hint':
      'Hub bilgisayarında "gateway" yazın ve çıkan QR kodu okutun.',
  'gateway.pair.manual': 'Elle gir',
  'gateway.pair.address': 'Hub adresi (ör. 192.168.1.20)',
  'gateway.pair.fingerprint': 'CA parmak izi',
  'gateway.pair.code': 'Eşleşme kodu (8 rakam)',
  'gateway.pair.submit': 'Eşleş',
  'gateway.pair.working': 'Eşleşiliyor…',
  'gateway.error.invalid_code': 'Bu bir gateway eşleşme kodu değil.',
  'gateway.error.unreachable':
      'Hub\'a ulaşılamadı. Telefonun hub ile aynı ağda olduğundan emin olun.',
  'gateway.error.fingerprint':
      'Sertifika parmak izi tutmuyor. Eşleşme güvenli değil ve durduruldu.',
  'gateway.error.rejected':
      'Hub kodu kabul etmedi; süresi dolmuş olabilir. Hub\'dan yeni kod isteyin.',
  'gateway.error.too_many':
      'Çok fazla hatalı deneme. Birkaç dakika sonra tekrar deneyin.',
  'gateway.status.connected': 'Hub\'a bağlı: {school}',
  'gateway.status.offline': 'Hub\'a ulaşılamıyor; yeniden denenecek.',
  'gateway.status.unpaired':
      'Hub bu telefonu artık tanımıyor. Yeniden eşleştirin.',
  'gateway.status.last_check': 'Son kontrol: {time}',
  'gateway.status.sent': 'Gönderilen: {count}',
  'gateway.status.failed': 'Hatalı: {count}',
  'gateway.status.recent': 'Son mesajlar',
  'gateway.status.none': 'Henüz mesaj gönderilmedi.',
  'gateway.status.keep_open': 'Bu ekran açık ve telefon şarjda kalmalı.',
  'gateway.permission.needed': 'SMS gönderme izni gerekli.',
  'gateway.permission.grant': 'İzin ver',
  'gateway.unpair': 'Eşleşmeyi kaldır',
  'gateway.unpair.confirm': 'Bu telefon artık SMS göndermeyecek. Emin misiniz?',
  'gateway.confirm.yes': 'Kaldır',
  'gateway.confirm.no': 'Vazgeç',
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
  'gateway.title': 'بوابة الرسائل Lumen',
  'gateway.intro':
      'هذا الهاتف هو بوابة الرسائل القصيرة للمدرسة: يرسل إلى أولياء الأمور الرسائل التي وافق عليها المعلم.',
  'gateway.pair.scan': 'امسح رمز QR الخاص بالمحور',
  'gateway.pair.hint':
      'اكتب "gateway" على حاسوب المحور وامسح رمز QR الذي يظهر.',
  'gateway.pair.manual': 'إدخال يدوي',
  'gateway.pair.address': 'عنوان المحور (مثال: 192.168.1.20)',
  'gateway.pair.fingerprint': 'بصمة شهادة المدرسة',
  'gateway.pair.code': 'رمز الاقتران (8 أرقام)',
  'gateway.pair.submit': 'اقتران',
  'gateway.pair.working': 'جارٍ الاقتران…',
  'gateway.error.invalid_code': 'هذا ليس رمز اقتران للبوابة.',
  'gateway.error.unreachable':
      'تعذّر الوصول إلى المحور. تأكد من أن الهاتف على نفس الشبكة.',
  'gateway.error.fingerprint':
      'بصمة الشهادة غير مطابقة. الاقتران غير آمن وتم إيقافه.',
  'gateway.error.rejected':
      'رفض المحور الرمز؛ ربما انتهت صلاحيته. اطلب رمزًا جديدًا من المحور.',
  'gateway.error.too_many': 'محاولات خاطئة كثيرة. حاول مرة أخرى بعد بضع دقائق.',
  'gateway.status.connected': 'متصل بالمحور: {school}',
  'gateway.status.offline': 'تعذّر الوصول إلى المحور؛ ستتم إعادة المحاولة.',
  'gateway.status.unpaired':
      'لم يعد المحور يتعرف على هذا الهاتف. أعد الاقتران.',
  'gateway.status.last_check': 'آخر فحص: {time}',
  'gateway.status.sent': 'المُرسلة: {count}',
  'gateway.status.failed': 'الفاشلة: {count}',
  'gateway.status.recent': 'آخر الرسائل',
  'gateway.status.none': 'لم تُرسل أي رسالة بعد.',
  'gateway.status.keep_open':
      'يجب أن تبقى هذه الشاشة مفتوحة والهاتف موصولًا بالشاحن.',
  'gateway.permission.needed': 'يلزم إذن إرسال الرسائل القصيرة.',
  'gateway.permission.grant': 'منح الإذن',
  'gateway.unpair': 'إزالة الاقتران',
  'gateway.unpair.confirm': 'لن يرسل هذا الهاتف رسائل بعد الآن. هل أنت متأكد؟',
  'gateway.confirm.yes': 'إزالة',
  'gateway.confirm.no': 'تراجع',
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
  'gateway.title': 'Lumen SMS Gateway',
  'gateway.intro':
      'This phone is the school\'s SMS gateway: it sends teacher-approved messages to parents.',
  'gateway.pair.scan': 'Scan the hub QR code',
  'gateway.pair.hint':
      'Type "gateway" on the hub computer and scan the QR code it shows.',
  'gateway.pair.manual': 'Enter manually',
  'gateway.pair.address': 'Hub address (e.g. 192.168.1.20)',
  'gateway.pair.fingerprint': 'CA fingerprint',
  'gateway.pair.code': 'Pairing code (8 digits)',
  'gateway.pair.submit': 'Pair',
  'gateway.pair.working': 'Pairing…',
  'gateway.error.invalid_code': 'This is not a gateway pairing code.',
  'gateway.error.unreachable':
      'Could not reach the hub. Make sure the phone is on the same network.',
  'gateway.error.fingerprint':
      'The certificate fingerprint does not match. Pairing is not safe and was stopped.',
  'gateway.error.rejected':
      'The hub rejected the code; it may have expired. Ask the hub for a new code.',
  'gateway.error.too_many':
      'Too many failed attempts. Try again in a few minutes.',
  'gateway.status.connected': 'Connected to hub: {school}',
  'gateway.status.offline': 'Hub unreachable; will retry.',
  'gateway.status.unpaired':
      'The hub no longer recognises this phone. Pair again.',
  'gateway.status.last_check': 'Last check: {time}',
  'gateway.status.sent': 'Sent: {count}',
  'gateway.status.failed': 'Failed: {count}',
  'gateway.status.recent': 'Recent messages',
  'gateway.status.none': 'No messages sent yet.',
  'gateway.status.keep_open': 'Keep this screen open and the phone charging.',
  'gateway.permission.needed': 'Permission to send SMS is required.',
  'gateway.permission.grant': 'Grant permission',
  'gateway.unpair': 'Remove pairing',
  'gateway.unpair.confirm': 'This phone will stop sending SMS. Are you sure?',
  'gateway.confirm.yes': 'Remove',
  'gateway.confirm.no': 'Cancel',
};
