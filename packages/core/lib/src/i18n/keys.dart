/// Ortak i18n anahtarları ve Katman 1 metinleri (§5.1, ADR-012).
///
/// Tüm istemciler aynı anahtarları kullanır. Her anahtar üç dilde bulunmalıdır;
/// `i18n_test.dart` bunu denetler.
library;

abstract final class I18nKeys {
  // Ana ekran (§3.1)
  static const appTitle = 'app.title';
  static const appTagline = 'app.tagline';
  static const roleTeacher = 'home.role.teacher';
  static const roleStudent = 'home.role.student';
  static const roleGuardian = 'home.role.guardian';
  static const hubSetup = 'home.hubSetup';
  static const sync = 'home.sync';
  static const language = 'home.language';
  static const hubConnected = 'home.hubConnected';
  static const hubDisconnected = 'home.hubDisconnected';

  // Eşitleme (§2.2)
  static const syncLast = 'sync.last';
  static const syncNever = 'sync.never';
  static const syncPathLan = 'sync.path.lan';
  static const syncPathQr = 'sync.path.qr';
  static const syncPathFile = 'sync.path.file';

  // Öğrenci Risk Durumu (§7, ADR-008)
  static const riskStatusTitle = 'risk.status.title';
  static const riskLightGreen = 'risk.light.green';
  static const riskLightYellow = 'risk.light.yellow';
  static const riskLightRed = 'risk.light.red';
  static const riskLevelGreen = 'risk.level.green';
  static const riskLevelYellow = 'risk.level.yellow';
  static const riskLevelRed = 'risk.level.red';
  static const riskParamAbsence = 'risk.param.absence';
  static const riskParamExam = 'risk.param.exam';
  static const riskParamMeeting = 'risk.param.meeting';
  static const riskScore = 'risk.score';
  static const riskDisclaimer = 'risk.disclaimer';
  static const reasonAbsenceHigh = 'risk.reason.absence_high';
  static const reasonAbsenceElevated = 'risk.reason.absence_elevated';
  static const reasonAbsenceRising = 'risk.reason.absence_rising';
  static const reasonExamLow = 'risk.reason.exam_low';
  static const reasonExamBelowTarget = 'risk.reason.exam_below_target';
  static const reasonExamDropping = 'risk.reason.exam_dropping';
  static const reasonMeetingsLow = 'risk.reason.meetings_low';
  static const reasonMeetingsBelowTarget = 'risk.reason.meetings_below_target';
  static const reasonNoExams = 'risk.reason.no_exams';
  static const reasonAllGood = 'risk.reason.all_good';

  // Yoklama
  static const attendanceRemaining = 'attendance.remaining';

  // Yapay zeka kaynak etiketleri (§4)
  static const aiSourceTemplate = 'ai.source.template';
  static const aiSourceHubModel = 'ai.source.hubModel';
  static const aiSourceDeviceModel = 'ai.source.deviceModel';
  static const aiSourceCloud = 'ai.source.cloud';

  // Çeviri etiketleri (§8)
  static const translated = 'translation.translated';
  static const notTranslated = 'translation.notTranslated';

  // SMS (§6)
  static const smsTemplateRisk = 'sms.template.risk';
  static const smsLengthWarning = 'sms.lengthWarning';
  static const smsNoConsent = 'sms.noConsent';

  // Giriş (§3)
  static const authNotInRoster = 'auth.notInRoster';
  static const authSmsOnly = 'auth.smsOnly';
}

/// Dil kodu → (anahtar → metin). Parametreler `{ad}` biçimindedir.
const Map<String, Map<String, String>> translations = {
  'tr': {
    'app.title': 'Lumen',
    'app.tagline': 'Her öğrenci için erken destek',
    'home.role.teacher': 'Öğretmen',
    'home.role.student': 'Öğrenci',
    'home.role.guardian': 'Veli',
    'home.hubSetup': 'Okul kurulumu (Hub)',
    'home.sync': 'Eşitle',
    'home.language': 'Dil',
    'home.hubConnected': 'Hub bağlı',
    'home.hubDisconnected': 'Hub bağlı değil',
    'sync.last': 'Son eşitleme: {date} ({path})',
    'sync.never': 'Henüz eşitlenmedi',
    'sync.path.lan': 'Yerel ağ',
    'sync.path.qr': 'QR',
    'sync.path.file': 'Dosya',
    'risk.status.title': 'Öğrenci Risk Durumu',
    'risk.light.green': 'YEŞİL',
    'risk.light.yellow': 'SARI',
    'risk.light.red': 'KIRMIZI',
    'risk.level.green': 'düşük risk',
    'risk.level.yellow': 'orta risk',
    'risk.level.red': 'yüksek risk',
    'risk.param.absence': 'Devamsızlık',
    'risk.param.exam': 'Sınav ortalaması',
    'risk.param.meeting': 'Veli görüşmesi',
    'risk.score': 'Skor: {score}',
    'risk.disclaimer': 'Bu bir öneridir; son karar öğretmenindir.',
    'risk.reason.absence_high': 'Devamsızlık yüksek',
    'risk.reason.absence_elevated': 'Devamsızlık dikkat gerektiriyor',
    'risk.reason.absence_rising': 'Devamsızlık son iki haftada arttı',
    'risk.reason.exam_low': 'Sınav ortalaması düşük',
    'risk.reason.exam_below_target': 'Sınav ortalaması hedefin altında',
    'risk.reason.exam_dropping': 'Son sınavda belirgin düşüş var',
    'risk.reason.meetings_low': 'Veli görüşmesi çok az',
    'risk.reason.meetings_below_target': 'Veli görüşmesi hedefin altında',
    'risk.reason.no_exams': 'Henüz sınav yok',
    'risk.reason.all_good': 'Her şey yolunda',
    'attendance.remaining': 'Kalan devamsızlık hakkı: {days} gün',
    'ai.source.template': 'şablon',
    'ai.source.hubModel': 'hub modeli',
    'ai.source.deviceModel': 'cihaz modeli',
    'ai.source.cloud': 'bulut',
    'translation.translated': 'Çevrildi',
    'translation.notTranslated': 'Çevrilmedi',
    'sms.template.risk': '{name} için dönem bilgisi: Devamsızlık {days} gün. '
        'Risk durumu: {light} ({level}). Lütfen okulla görüşün.',
    'sms.lengthWarning':
        'Mesaj {segments} parça SMS olarak gidecek ({units} karakter).',
    'sms.noConsent': 'Veli rızası olmadan SMS kuyruğuna eklenemez.',
    'auth.notInRoster': 'Bu kişi sınıf listesinde yok; giriş yapılamaz.',
    'auth.smsOnly': 'Bu veli yalnızca SMS ile bilgilendirilir.',
  },
  'ar': {
    'app.title': 'لومن',
    'app.tagline': 'دعم مبكر لكل طالب',
    'home.role.teacher': 'المعلّم',
    'home.role.student': 'الطالب',
    'home.role.guardian': 'وليّ الأمر',
    'home.hubSetup': 'إعداد المدرسة (الخادم المحلي)',
    'home.sync': 'مزامنة',
    'home.language': 'اللغة',
    'home.hubConnected': 'الخادم المحلي متصل',
    'home.hubDisconnected': 'الخادم المحلي غير متصل',
    'sync.last': 'آخر مزامنة: {date} ({path})',
    'sync.never': 'لم تتم المزامنة بعد',
    'sync.path.lan': 'الشبكة المحلية',
    'sync.path.qr': 'رمز QR',
    'sync.path.file': 'ملف',
    'risk.status.title': 'حالة خطر الطالب',
    'risk.light.green': 'أخضر',
    'risk.light.yellow': 'أصفر',
    'risk.light.red': 'أحمر',
    'risk.level.green': 'خطر منخفض',
    'risk.level.yellow': 'خطر متوسط',
    'risk.level.red': 'خطر مرتفع',
    'risk.param.absence': 'الغياب',
    'risk.param.exam': 'معدل الاختبارات',
    'risk.param.meeting': 'لقاءات أولياء الأمور',
    'risk.score': 'الدرجة: {score}',
    'risk.disclaimer': 'هذا اقتراح؛ القرار النهائي للمعلّم.',
    'risk.reason.absence_high': 'الغياب مرتفع',
    'risk.reason.absence_elevated': 'الغياب يحتاج إلى متابعة',
    'risk.reason.absence_rising': 'ازداد الغياب في الأسبوعين الأخيرين',
    'risk.reason.exam_low': 'معدل الاختبارات منخفض',
    'risk.reason.exam_below_target': 'معدل الاختبارات أقل من المستهدف',
    'risk.reason.exam_dropping': 'انخفاض واضح في الاختبار الأخير',
    'risk.reason.meetings_low': 'لقاءات أولياء الأمور قليلة جدًا',
    'risk.reason.meetings_below_target': 'لقاءات أولياء الأمور أقل من المستهدف',
    'risk.reason.no_exams': 'لا توجد اختبارات بعد',
    'risk.reason.all_good': 'كل شيء على ما يرام',
    'attendance.remaining': 'الأيام المتبقية من حق الغياب: {days}',
    'ai.source.template': 'قالب',
    'ai.source.hubModel': 'نموذج الخادم المحلي',
    'ai.source.deviceModel': 'نموذج الجهاز',
    'ai.source.cloud': 'السحابة',
    'translation.translated': 'مترجم',
    'translation.notTranslated': 'غير مترجم',
    'sms.template.risk':
        'معلومات الفصل الدراسي عن {name}: الغياب {days} يومًا. '
            'حالة الخطر: {light} ({level}). يرجى التواصل مع المدرسة.',
    'sms.lengthWarning':
        'سيتم إرسال الرسالة في {segments} أجزاء ({units} حرفًا).',
    'sms.noConsent':
        'لا يمكن إضافة رسالة إلى قائمة الانتظار دون موافقة وليّ الأمر.',
    'auth.notInRoster':
        'هذا الشخص غير مدرج في قائمة الصف؛ لا يمكن تسجيل الدخول.',
    'auth.smsOnly': 'يتم إبلاغ وليّ الأمر هذا عبر الرسائل القصيرة فقط.',
  },
  'en': {
    'app.title': 'Lumen',
    'app.tagline': 'Early support for every student',
    'home.role.teacher': 'Teacher',
    'home.role.student': 'Student',
    'home.role.guardian': 'Parent',
    'home.hubSetup': 'School setup (Hub)',
    'home.sync': 'Sync',
    'home.language': 'Language',
    'home.hubConnected': 'Hub connected',
    'home.hubDisconnected': 'Hub not connected',
    'sync.last': 'Last sync: {date} ({path})',
    'sync.never': 'Not synced yet',
    'sync.path.lan': 'Local network',
    'sync.path.qr': 'QR',
    'sync.path.file': 'File',
    'risk.status.title': 'Student Risk Status',
    'risk.light.green': 'GREEN',
    'risk.light.yellow': 'YELLOW',
    'risk.light.red': 'RED',
    'risk.level.green': 'low risk',
    'risk.level.yellow': 'medium risk',
    'risk.level.red': 'high risk',
    'risk.param.absence': 'Absence',
    'risk.param.exam': 'Exam average',
    'risk.param.meeting': 'Parent meetings',
    'risk.score': 'Score: {score}',
    'risk.disclaimer':
        'This is a suggestion; the teacher makes the final decision.',
    'risk.reason.absence_high': 'Absence is high',
    'risk.reason.absence_elevated': 'Absence needs attention',
    'risk.reason.absence_rising': 'Absence rose in the last two weeks',
    'risk.reason.exam_low': 'Exam average is low',
    'risk.reason.exam_below_target': 'Exam average is below target',
    'risk.reason.exam_dropping': 'Clear drop in the latest exam',
    'risk.reason.meetings_low': 'Very few parent meetings',
    'risk.reason.meetings_below_target': 'Parent meetings are below target',
    'risk.reason.no_exams': 'No exams yet',
    'risk.reason.all_good': 'All on track',
    'attendance.remaining': 'Remaining absence allowance: {days} days',
    'ai.source.template': 'template',
    'ai.source.hubModel': 'hub model',
    'ai.source.deviceModel': 'device model',
    'ai.source.cloud': 'cloud',
    'translation.translated': 'Translated',
    'translation.notTranslated': 'Not translated',
    'sms.template.risk': 'Term update for {name}: {days} days absent. '
        'Risk status: {light} ({level}). Please contact the school.',
    'sms.lengthWarning':
        'Message will be sent as {segments} SMS parts ({units} characters).',
    'sms.noConsent': 'An SMS cannot be queued without parent consent.',
    'auth.notInRoster':
        'This person is not on the class roster; sign-in is not allowed.',
    'auth.smsOnly': 'This parent is informed by SMS only.',
  },
};
