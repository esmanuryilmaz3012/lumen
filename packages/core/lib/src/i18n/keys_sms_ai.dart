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

  /// Risk SMS'i (§6, ADR-045). `{absence}`, [countKey] ile kurulan
  /// "12 gün" ifadesidir; ad ve sayılar eski telefonlar için RLM ile ayrılır.
  static const riskMessage = 'sms.risk.message';

  /// Sayılı ifadeler: [countKey] ile `.one/.two/.few/.many/.other` seçilir.
  static const countDays = 'sms.count.days';
  static const countExams = 'ai.count.exams';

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

  // Yapay zeka (Adım 9, ADR-043).
  static const aiTeacherCheck = 'ai.teacher_check';
  static const aiTranslated = 'ai.translated';
  static const aiNotTranslated = 'ai.not_translated';
  static const aiLessonNotSimplified = 'ai.lesson.not_simplified';
  static const aiLessonSimplified = 'ai.lesson.simplified';
  static const aiTaskExamAnalysis = 'ai.task.examAnalysis';
  static const aiTaskAbsenceChecklist = 'ai.task.absenceChecklist';
  static const aiTaskGuardianDraft = 'ai.task.guardianDraft';
  static const aiTaskLessonExplain = 'ai.task.lessonExplain';
  static const aiTaskTranslate = 'ai.task.translate';
  static const aiExamNone = 'ai.exam.none';
  static const aiExamAverage = 'ai.exam.average';
  static const aiExamBest = 'ai.exam.best';
  static const aiExamWorst = 'ai.exam.worst';
  static const aiAbsenceNone = 'ai.absence.none';
  static const aiAbsenceSummary = 'ai.absence.summary';
  static const aiAbsenceIntro = 'ai.absence.intro';
  static const aiGuardianExamAvg = 'ai.guardian.exam_avg';
  static const aiGuardianExamNone = 'ai.guardian.exam_none';
  static const aiGuardianDraft = 'ai.guardian.draft';

  static String aiTask(String task) => 'ai.task.$task';
  static String aiExamTrend(String trend) => 'ai.exam.trend.$trend';
  static String aiExamGuardian(String trend) => 'ai.exam.guardian.$trend';
  static String aiExamSuggest(String code) => 'ai.exam.suggest.$code';
  static String aiAbsencePattern(String code) => 'ai.absence.pattern.$code';
  static String aiAbsenceReason(String code) => 'ai.absence.reason.$code';
}

/// SMS durumunun i18n anahtarı. Parametre `SmsStatus.name`'dir; böylece bu
/// dosya `sms/` paketine bağımlı olmaz.
String smsStatusKey(String statusName) => 'sms.status.$statusName';

/// Sayı biçimi kategorileri (CLDR). Her sayılı ifade bu beş anahtarla, her
/// dilde yazılır; dilin ayırmadığı biçimler aynı metni taşır (ADR-045).
const countCategories = ['one', 'two', 'few', 'many', 'other'];

/// [n] için dile uygun sayılı ifade anahtarı: `countKey('sms.count.days', 3,
/// 'ar')` → `sms.count.days.few`.
///
/// - tr: her zaman `other` ("1 gün", "5 gün").
/// - en: 1 → `one`, diğerleri `other`.
/// - ar: 1 `one`, 2 `two`, n%100 3–10 `few`, n%100 11–99 `many`, diğerleri
///   (0, 100, 101, 102…) `other`.
String countKey(String base, int n, String localeCode) {
  final lang = localeCode.split(RegExp('[-_]')).first.toLowerCase();
  final category = switch (lang) {
    'en' => n == 1 ? 'one' : 'other',
    'ar' => switch (n) {
        1 => 'one',
        2 => 'two',
        _ when n % 100 >= 3 && n % 100 <= 10 => 'few',
        _ when n % 100 >= 11 && n % 100 <= 99 => 'many',
        _ => 'other',
      },
    _ => 'other',
  };
  return '$base.$category';
}

/// Gateway'in bildirdiği gönderim hatası kodları (`MainActivity.kt`).
const smsFailureCodes = [
  'generic_failure',
  'no_service',
  'radio_off',
  'null_pdu',
  'timeout',
];

/// Hata kodunun ekrandaki metni: bilinen kod için `sms.failed.<kod>`, değilse
/// kodu parantezde gösteren `sms.failed.other` (parametre: `reason`).
String smsFailureKey(String? code) =>
    smsFailureCodes.contains(code) ? 'sms.failed.$code' : 'sms.failed.other';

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
  'sms.risk.message':
      '{name} için dönem bilgisi: Devamsızlık {absence}. Risk durumu: {light} ({level}). Lütfen okulla görüşün.',
  'sms.count.days.one': '{n} gün',
  'sms.count.days.two': '{n} gün',
  'sms.count.days.few': '{n} gün',
  'sms.count.days.many': '{n} gün',
  'sms.count.days.other': '{n} gün',
  'ai.count.exams.one': '{n} sınav',
  'ai.count.exams.two': '{n} sınav',
  'ai.count.exams.few': '{n} sınav',
  'ai.count.exams.many': '{n} sınav',
  'ai.count.exams.other': '{n} sınav',
  'sms.failed.generic_failure': 'Gönderilemedi: operatör mesajı kabul etmedi.',
  'sms.failed.no_service': 'Gönderilemedi: gateway telefonunda şebeke yok.',
  'sms.failed.radio_off':
      'Gönderilemedi: gateway telefonu uçak modunda ya da şebekesi kapalı.',
  'sms.failed.null_pdu': 'Gönderilemedi: mesaj hazırlanamadı.',
  'sms.failed.timeout': 'Gönderilemedi: operatörden yanıt gelmedi.',
  'sms.failed.other': 'Gönderilemedi ({reason}).',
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
  'gateway.pair.code': 'Eşleşme kodu (8 haneli)',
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
  'ai.teacher_check': 'Bu bir öneridir; öğretmen doğrulamalıdır.',
  'ai.translated': 'Çevrildi',
  'ai.not_translated': 'Çevrilmedi',
  'ai.lesson.not_simplified':
      'Sade açıklama hazırlanamadı; özgün metin gösteriliyor.',
  'ai.lesson.simplified': 'Veli için sade dille açıklama',
  'ai.task.examAnalysis': 'Sınav analizi',
  'ai.task.absenceChecklist': 'Devamsızlık kontrol listesi',
  'ai.task.guardianDraft': 'Veli bilgilendirme taslağı',
  'ai.task.lessonExplain': 'Ders notunun sade açıklaması',
  'ai.task.translate': 'Çeviri',
  'ai.exam.none': 'Bu dönem için sınav notu yok.',
  'ai.exam.average': 'Dönem ortalaması %{avg} ({exams}).',
  'ai.exam.best': 'En yüksek: {exam}.',
  'ai.exam.worst': 'En düşük: {exam}.',
  'ai.exam.trend.up': 'Son sınavda yükseliş var.',
  'ai.exam.trend.down': 'Son sınavda düşüş var.',
  'ai.exam.trend.flat': 'Sonuçlar dengeli.',
  'ai.exam.trend.insufficient': 'Eğilim için en az iki sınav gerekir.',
  'ai.exam.guardian.up':
      'Çocuğunuzun sınav ortalaması %{avg}; son sınavda güzel bir ilerleme var.',
  'ai.exam.guardian.down':
      'Çocuğunuzun sınav ortalaması %{avg}; son sınavda biraz düşüş var, birlikte destekleyebiliriz.',
  'ai.exam.guardian.flat':
      'Çocuğunuzun sınav ortalaması %{avg}; sonuçlar dengeli.',
  'ai.exam.guardian.insufficient': 'Çocuğunuzun sınav ortalaması %{avg}.',
  'ai.exam.suggest.review_weak_topics':
      'Düşük kalan sınavın konularını kısa bir tekrarla gözden geçirin.',
  'ai.exam.suggest.extra_practice': 'Ek alıştırma verin.',
  'ai.exam.suggest.check_understanding':
      'Temel kavramları anlayıp anlamadığını sınıfta kontrol edin.',
  'ai.exam.suggest.peer_study': 'Akranla birlikte çalışmayı önerin.',
  'ai.exam.suggest.meet_guardian': 'Veliyle kısa bir görüşme planlayın.',
  'ai.exam.suggest.praise_progress': 'İlerlemeyi takdir edin.',
  'ai.absence.none': 'Bu dönem devamsızlık yok.',
  'ai.absence.summary':
      'Dönemde {absence} devamsızlık; son iki haftada {last}, önceki iki haftada {prev} gün.',
  'ai.absence.intro': 'Olası nedenler (kontrol listesi):',
  'ai.absence.pattern.rising': 'Son iki haftada devamsızlık artıyor.',
  'ai.absence.pattern.monday_cluster': 'Devamsızlıklar çoğunlukla pazartesi.',
  'ai.absence.pattern.friday_cluster': 'Devamsızlıklar çoğunlukla cuma.',
  'ai.absence.pattern.consecutive_days': 'Art arda birkaç gün devamsızlık var.',
  'ai.absence.pattern.near_limit': 'Devamsızlık hakkının sonuna yaklaşıyor.',
  'ai.absence.reason.transport': 'Ulaşım',
  'ai.absence.reason.economic': 'Ekonomik',
  'ai.absence.reason.digital_access': 'Dijital erişim',
  'ai.absence.reason.seasonal_work': 'Mevsimlik iş',
  'ai.absence.reason.school_climate': 'Okul ortamı ve arkadaş ilişkileri',
  'ai.absence.reason.other': 'Diğer',
  'ai.guardian.exam_avg': 'sınav ortalaması %{avg}',
  'ai.guardian.exam_none': 'henüz sınav notu yok',
  'ai.guardian.draft':
      'Sayın veli, {name} için dönem bilgisi: devamsızlık {absence}, {exam}. Genel durum: {light} ({level}). Öğrencimizin gelişimini birlikte desteklemek için sizinle görüşmek isteriz. Saygılarımızla, sınıf öğretmeni.',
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
  'sms.risk.message':
      'معلومات الفصل الدراسي عن {name}: الغياب {absence}. حالة الخطر: {light} ({level}). يرجى التواصل مع المدرسة.',
  'sms.count.days.one': '{n} يوم',
  'sms.count.days.two': '{n} يومان',
  'sms.count.days.few': '{n} أيام',
  'sms.count.days.many': '{n} يومًا',
  'sms.count.days.other': '{n} يوم',
  'ai.count.exams.one': '{n} امتحان',
  'ai.count.exams.two': '{n} امتحانان',
  'ai.count.exams.few': '{n} امتحانات',
  'ai.count.exams.many': '{n} امتحانًا',
  'ai.count.exams.other': '{n} امتحان',
  'sms.failed.generic_failure':
      'تعذّر الإرسال: لم تقبل شركة الاتصالات الرسالة.',
  'sms.failed.no_service': 'تعذّر الإرسال: لا توجد شبكة على هاتف البوابة.',
  'sms.failed.radio_off':
      'تعذّر الإرسال: هاتف البوابة في وضع الطيران أو الشبكة مغلقة.',
  'sms.failed.null_pdu': 'تعذّر الإرسال: لم يمكن تجهيز الرسالة.',
  'sms.failed.timeout': 'تعذّر الإرسال: لم يصل رد من شركة الاتصالات.',
  'sms.failed.other': 'تعذّر الإرسال ({reason}).',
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
      'تعذّر الوصول إلى المحور. تأكد من أن الهاتف على شبكة المحور نفسها.',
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
  'ai.teacher_check': 'هذا اقتراح فقط؛ يجب أن يتحقق منه المعلم.',
  'ai.translated': 'مترجم',
  'ai.not_translated': 'غير مترجم',
  'ai.lesson.not_simplified': 'تعذّر إعداد شرح مبسّط؛ يُعرض النص الأصلي.',
  'ai.lesson.simplified': 'شرح مبسّط لوليّ الأمر',
  'ai.task.examAnalysis': 'تحليل الامتحانات',
  'ai.task.absenceChecklist': 'قائمة مراجعة الغياب',
  'ai.task.guardianDraft': 'مسودة رسالة لوليّ الأمر',
  'ai.task.lessonExplain': 'شرح مبسّط لملاحظة الدرس',
  'ai.task.translate': 'ترجمة',
  'ai.exam.none': 'لا توجد درجات امتحانات لهذا الفصل.',
  'ai.exam.average': 'معدل الفصل {avg}% ({exams}).',
  'ai.exam.best': 'الأعلى: {exam}.',
  'ai.exam.worst': 'الأدنى: {exam}.',
  'ai.exam.trend.up': 'هناك تحسّن في الامتحان الأخير.',
  'ai.exam.trend.down': 'هناك تراجع في الامتحان الأخير.',
  'ai.exam.trend.flat': 'النتائج مستقرة.',
  'ai.exam.trend.insufficient': 'يلزم امتحانان على الأقل لمعرفة الاتجاه.',
  'ai.exam.guardian.up':
      'معدل طفلكم في الامتحانات {avg}%؛ هناك تقدم جيد في الامتحان الأخير.',
  'ai.exam.guardian.down':
      'معدل طفلكم في الامتحانات {avg}%؛ هناك تراجع بسيط في الامتحان الأخير ويمكننا دعم طفلكم معًا.',
  'ai.exam.guardian.flat': 'معدل طفلكم في الامتحانات {avg}%؛ النتائج مستقرة.',
  'ai.exam.guardian.insufficient': 'معدل طفلكم في الامتحانات {avg}%.',
  'ai.exam.suggest.review_weak_topics':
      'راجعوا موضوعات الامتحان الأضعف بمراجعة قصيرة.',
  'ai.exam.suggest.extra_practice': 'قدّموا تمارين إضافية.',
  'ai.exam.suggest.check_understanding':
      'تحققوا في الصف من فهم المفاهيم الأساسية.',
  'ai.exam.suggest.peer_study': 'اقترحوا الدراسة مع زميل.',
  'ai.exam.suggest.meet_guardian': 'خطّطوا للقاء قصير مع وليّ الأمر.',
  'ai.exam.suggest.praise_progress': 'أثنوا على التقدم.',
  'ai.absence.none': 'لا يوجد غياب في هذا الفصل.',
  'ai.absence.summary':
      'غياب {absence} في الفصل؛ {last} في الأسبوعين الأخيرين و{prev} في الأسبوعين السابقين.',
  'ai.absence.intro': 'الأسباب المحتملة (قائمة مراجعة):',
  'ai.absence.pattern.rising': 'الغياب يتزايد في الأسبوعين الأخيرين.',
  'ai.absence.pattern.monday_cluster': 'الغياب غالبًا يوم الاثنين.',
  'ai.absence.pattern.friday_cluster': 'الغياب غالبًا يوم الجمعة.',
  'ai.absence.pattern.consecutive_days': 'هناك غياب لعدة أيام متتالية.',
  'ai.absence.pattern.near_limit': 'يقترب من الحد المسموح للغياب.',
  'ai.absence.reason.transport': 'المواصلات',
  'ai.absence.reason.economic': 'اقتصادية',
  'ai.absence.reason.digital_access': 'الوصول الرقمي',
  'ai.absence.reason.seasonal_work': 'العمل الموسمي',
  'ai.absence.reason.school_climate': 'بيئة المدرسة والعلاقات مع الزملاء',
  'ai.absence.reason.other': 'أخرى',
  'ai.guardian.exam_avg': 'معدل الامتحانات {avg}%',
  'ai.guardian.exam_none': 'لا توجد درجات امتحانات بعد',
  'ai.guardian.draft':
      'وليّ الأمر الكريم، معلومات الفصل عن {name}: الغياب {absence}، {exam}. الحالة العامة: {light} ({level}). نرغب في التحدث معكم لدعم تقدّم الطالب معًا. مع التحية، معلم الصف.',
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
  'sms.skip.no_sms_guardian': 'No parent receives updates by SMS.',
  'sms.skip.already_queued':
      'A message for this parent is already awaiting approval.',
  'sms.cancelled.consent_withdrawn':
      'Not sent because the parent withdrew consent.',
  'sms.cancelled.not_in_roster':
      'Not sent because the parent is no longer on the class list.',
  'sms.cancelled.no_phone':
      'Not sent because the parent\'s number was deleted.',
  'sms.failed.reason': 'Could not be sent ({reason}).',
  'sms.risk.message':
      'Term update for {name}: {absence} absent. Risk status: {light} ({level}). Please contact the school.',
  'sms.count.days.one': '{n} day',
  'sms.count.days.two': '{n} days',
  'sms.count.days.few': '{n} days',
  'sms.count.days.many': '{n} days',
  'sms.count.days.other': '{n} days',
  'ai.count.exams.one': '{n} exam',
  'ai.count.exams.two': '{n} exams',
  'ai.count.exams.few': '{n} exams',
  'ai.count.exams.many': '{n} exams',
  'ai.count.exams.other': '{n} exams',
  'sms.failed.generic_failure':
      'Could not be sent: the carrier did not accept the message.',
  'sms.failed.no_service':
      'Could not be sent: the gateway phone has no signal.',
  'sms.failed.radio_off':
      'Could not be sent: the gateway phone is in airplane mode or its radio is off.',
  'sms.failed.null_pdu':
      'Could not be sent: the message could not be prepared.',
  'sms.failed.timeout': 'Could not be sent: no response from the carrier.',
  'sms.failed.other': 'Could not be sent ({reason}).',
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
      'The hub no longer recognizes this phone. Pair again.',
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
  'ai.teacher_check': 'This is a suggestion; the teacher must verify it.',
  'ai.translated': 'Translated',
  'ai.not_translated': 'Not translated',
  'ai.lesson.not_simplified':
      'A plain-language explanation could not be prepared; showing the original text.',
  'ai.lesson.simplified': 'Plain-language explanation for parents',
  'ai.task.examAnalysis': 'Exam analysis',
  'ai.task.absenceChecklist': 'Absence checklist',
  'ai.task.guardianDraft': 'Parent message draft',
  'ai.task.lessonExplain': 'Plain explanation of the lesson note',
  'ai.task.translate': 'Translation',
  'ai.exam.none': 'No exam scores for this term.',
  'ai.exam.average': 'Term average {avg}% ({exams}).',
  'ai.exam.best': 'Highest: {exam}.',
  'ai.exam.worst': 'Lowest: {exam}.',
  'ai.exam.trend.up': 'The latest exam shows improvement.',
  'ai.exam.trend.down': 'The latest exam shows a decline.',
  'ai.exam.trend.flat': 'Results are steady.',
  'ai.exam.trend.insufficient': 'At least two exams are needed to see a trend.',
  'ai.exam.guardian.up':
      'Your child\'s exam average is {avg}%; the latest exam shows good progress.',
  'ai.exam.guardian.down':
      'Your child\'s exam average is {avg}%; the latest exam dipped a little, and we can support them together.',
  'ai.exam.guardian.flat':
      'Your child\'s exam average is {avg}%; results are steady.',
  'ai.exam.guardian.insufficient': 'Your child\'s exam average is {avg}%.',
  'ai.exam.suggest.review_weak_topics':
      'Briefly review the topics of the weakest exam.',
  'ai.exam.suggest.extra_practice': 'Give extra practice.',
  'ai.exam.suggest.check_understanding':
      'Check understanding of the basic concepts in class.',
  'ai.exam.suggest.peer_study': 'Suggest studying with a peer.',
  'ai.exam.suggest.meet_guardian': 'Plan a short meeting with the parent.',
  'ai.exam.suggest.praise_progress': 'Acknowledge the progress.',
  'ai.absence.none': 'No absences this term.',
  'ai.absence.summary':
      '{absence} absent this term; {last} in the last two weeks, {prev} in the two weeks before.',
  'ai.absence.intro': 'Possible reasons (checklist):',
  'ai.absence.pattern.rising': 'Absences are rising in the last two weeks.',
  'ai.absence.pattern.monday_cluster': 'Absences are mostly on Mondays.',
  'ai.absence.pattern.friday_cluster': 'Absences are mostly on Fridays.',
  'ai.absence.pattern.consecutive_days': 'There are several absences in a row.',
  'ai.absence.pattern.near_limit': 'Close to the absence limit.',
  'ai.absence.reason.transport': 'Transport',
  'ai.absence.reason.economic': 'Economic',
  'ai.absence.reason.digital_access': 'Digital access',
  'ai.absence.reason.seasonal_work': 'Seasonal work',
  'ai.absence.reason.school_climate': 'School climate and peer relations',
  'ai.absence.reason.other': 'Other',
  'ai.guardian.exam_avg': 'exam average {avg}%',
  'ai.guardian.exam_none': 'no exam scores yet',
  'ai.guardian.draft':
      'Dear parent, term information for {name}: {absence} absent, {exam}. Overall status: {light} ({level}). We would like to talk with you to support the student\'s progress together. Kind regards, class teacher.',
};
