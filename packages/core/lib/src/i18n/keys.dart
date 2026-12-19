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

  // Mobil ekranlar (Adım 4)
  static const appDescription = 'app.description';
  static const chooseLanguage = 'home.chooseLanguage';
  static const syncNeedsHub = 'home.syncNeedsHub';
  static const syncDone = 'home.syncDone';
  static const syncFailed = 'home.syncFailed';
  static const syncRejected = 'home.syncRejected';
  static const eventInvalid = 'event.invalid';
  static const hubDiscover = 'hub.discover';
  static const hubDiscoverNone = 'hub.discoverNone';
  static const hubDiscoverFilled = 'hub.discoverFilled';
  static const hubTitle = 'hub.title';
  static const hubScanQr = 'hub.scanQr';
  static const hubManual = 'hub.manual';
  static const hubAddress = 'hub.address';
  static const hubFingerprint = 'hub.fingerprint';
  static const hubConnect = 'hub.connect';
  static const hubPaired = 'hub.paired';
  static const hubFingerprintMismatch = 'hub.fingerprintMismatch';
  static const hubUnreachable = 'hub.unreachable';
  static const hubInvalidQr = 'hub.invalidQr';
  static const hubNotPaired = 'hub.notPaired';
  static const authUsername = 'auth.username';
  static const authPassword = 'auth.password';
  static const authPin = 'auth.pin';
  static const authNewPin = 'auth.newPin';
  static const authRepeatPin = 'auth.repeatPin';
  static const authSignIn = 'auth.signIn';
  static const authSignOut = 'auth.signOut';
  static const authInvalidCredentials = 'auth.invalidCredentials';
  static const authWrongPin = 'auth.wrongPin';
  static const authLocked = 'auth.locked';
  static const authPinMismatch = 'auth.pinMismatch';
  static const authPinRule = 'auth.pinRule';
  static const authInviteCode = 'auth.inviteCode';
  static const authActivate = 'auth.activate';
  static const authInviteInvalid = 'auth.inviteInvalid';
  static const authTooManyAttempts = 'auth.tooManyAttempts';
  static const authNeedsHub = 'auth.needsHub';
  static const authNoAccount = 'auth.noAccount';
  static const authHaveInvite = 'auth.haveInvite';
  static const authOtherTeacher = 'auth.otherTeacher';
  static const authChooseAccount = 'auth.chooseAccount';
  static const authTokenExpiring = 'auth.tokenExpiring';
  static const authTokenExpired = 'auth.tokenExpired';
  static const authRemoved = 'auth.removed';
  static const kvkkTitle = 'kvkk.title';
  static const kvkkNotice = 'kvkk.notice';
  static const kvkkAccept = 'kvkk.accept';
  static const roleClass = 'role.class';
  static const rolePlaceholder = 'role.placeholder';
  static const commonCancel = 'common.cancel';
  static const commonContinue = 'common.continue';
  static const hubScanHint = 'hub.scanHint';
  static const hubReplaceWarning = 'hub.replaceWarning';
  static const kvkkMustAccept = 'kvkk.mustAccept';

  // Okul yöneticisi (ADR-017)
  static const roleAdmin = 'home.role.admin';
  static const authWrongRole = 'auth.wrongRole';
  static const adminHint = 'admin.hint';
  static const adminTeachers = 'admin.teachers';
  static const adminClasses = 'admin.classes';
  static const adminAddTeacher = 'admin.addTeacher';
  static const adminDisplayName = 'admin.displayName';
  static const adminAddClass = 'admin.addClass';
  static const adminClassName = 'admin.className';
  static const adminPickTeachers = 'admin.pickTeachers';
  static const adminAssignTeacher = 'admin.assignTeacher';
  static const adminNoTeachers = 'admin.noTeachers';
  static const adminNoClasses = 'admin.noClasses';
  static const adminNoneLeft = 'admin.noneLeft';
  static const adminTeacherFirst = 'admin.teacherFirst';
  static const adminSaved = 'admin.saved';
  static const adminUsernameRule = 'admin.usernameRule';
  static const adminPasswordRule = 'admin.passwordRule';
  static const adminNameRequired = 'admin.nameRequired';
  static const adminPickOne = 'admin.pickOne';
  static const adminUsernameTaken = 'admin.usernameTaken';
  static const adminFailed = 'admin.failed';
  static const adminSessionEnded = 'admin.sessionEnded';
  static const commonSave = 'common.save';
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
    'app.description':
        'Okulda, internet olmadan çalışan öğrenci takip ve destek uygulaması.',
    'home.chooseLanguage': 'Dil seçin',
    'home.syncNeedsHub': 'Eşitlemek için önce okul hub\'ına bağlanın.',
    'home.syncDone': 'Eşitlendi',
    'home.syncFailed': 'Eşitleme yapılamadı; hub\'a ulaşılamıyor.',
    'home.syncRejected':
        'Eşitlendi. {count} kayıt hub tarafından kabul edilmedi ve bu cihazdan '
            'kaldırıldı (ör. sınıftan çıkarılmış öğrenci).',
    'event.invalid':
        'Kayıt geçersiz: öğrenci sınıf listesinde değil veya bilgiler eksik.',
    'hub.discover': 'Ağdaki hub\'ları ara',
    'hub.discoverNone': 'Ağda hub bulunamadı. QR kodu tarayın.',
    'hub.discoverFilled':
        'Adres dolduruldu. Parmak izini hub ekranındakiyle karşılaştırarak '
            'girin.',
    'hub.title': 'Okul hub\'ına bağlan',
    'hub.scanQr': 'QR kodu tara',
    'hub.manual': 'Elle gir',
    'hub.address': 'Hub adresi (ör. 192.168.1.20)',
    'hub.fingerprint': 'Sertifika parmak izi',
    'hub.connect': 'Bağlan',
    'hub.paired': 'Bağlandı: {school}',
    'hub.fingerprintMismatch':
        'Parmak izi tutmuyor. Bu hub\'a güvenmeyin ve öğretmeninize haber verin.',
    'hub.unreachable':
        'Hub\'a ulaşılamadı. Okulun Wi-Fi ağında olduğunuzdan emin olun.',
    'hub.invalidQr': 'Bu QR kod bir Lumen hub kodu değil.',
    'hub.notPaired': 'Önce okul hub\'ına bağlanın.',
    'auth.username': 'Kullanıcı adı',
    'auth.password': 'Şifre',
    'auth.pin': 'PIN',
    'auth.newPin': 'Yeni PIN (4–6 rakam)',
    'auth.repeatPin': 'PIN\'i tekrar girin',
    'auth.signIn': 'Giriş yap',
    'auth.signOut': 'Çıkış yap',
    'auth.invalidCredentials': 'Kullanıcı adı, şifre veya PIN hatalı.',
    'auth.wrongPin': 'PIN hatalı. Kalan deneme: {left}',
    'auth.locked':
        'Çok fazla hatalı deneme. {minutes} dakika sonra tekrar deneyin.',
    'auth.pinMismatch': 'PIN\'ler eşleşmedi.',
    'auth.pinRule': 'PIN 4–6 rakam olmalı.',
    'auth.inviteCode': 'Davet kodu (6 rakam)',
    'auth.activate': 'Etkinleştir',
    'auth.inviteInvalid':
        'Davet kodu geçersiz, kullanılmış veya süresi dolmuş.',
    'auth.tooManyAttempts':
        'Çok fazla hatalı deneme. Birkaç dakika sonra tekrar deneyin.',
    'auth.needsHub': 'İlk giriş için okul hub\'ına bağlı olmalısınız.',
    'auth.noAccount': 'Bu cihazda kayıtlı hesap yok.',
    'auth.haveInvite': 'Davet kodum var',
    'auth.otherTeacher': 'Başka öğretmen hesabıyla giriş',
    'auth.chooseAccount': 'Hesap seçin',
    'auth.tokenExpiring':
        'Oturumunuz {days} gün içinde bitecek. Okul ağındayken yeniden giriş yapın.',
    'auth.tokenExpired':
        'Oturum süresi doldu: eşitleme için yeniden giriş gerekli. Uygulamayı kullanmaya devam edebilirsiniz.',
    'auth.removed':
        'Bu kişi sınıf listesinden çıkarıldı; bu cihazdaki verisi silindi.',
    'kvkk.title': 'Kişisel verilerin korunması',
    'kvkk.notice':
        'Lumen; devamsızlık, sınav ve veli görüşmesi bilgilerini yalnızca öğrencinin eğitimini desteklemek için okul içinde işler. Veriler okul bilgisayarında ve bu cihazda şifreli saklanır, internete gönderilmez. Bilgilerinizi görme, düzeltme ve silinmesini isteme hakkınız vardır; bunun için okulunuza başvurun.',
    'kvkk.accept': 'Okudum, anladım',
    'role.class': 'Sınıf: {name}',
    'role.placeholder': 'Bu bölümün ekranları sonraki sürümde gelecek.',
    'common.cancel': 'Vazgeç',
    'common.continue': 'Devam',
    'hub.scanHint': 'Hub bilgisayarının ekranındaki QR kodu kameraya gösterin.',
    'hub.replaceWarning':
        'Bu cihaz başka bir okulun hub\'ına bağlı. Devam ederseniz bu cihazdaki hesaplar silinir.',
    'kvkk.mustAccept': 'Devam etmek için aydınlatma metnini onaylayın.',
    'home.role.admin': 'Okul yöneticisi',
    'auth.wrongRole':
        'Bu hesap bu giriş için değil. Öğretmenler "Öğretmen", müdür "Okul yöneticisi" girişini kullanır.',
    'admin.hint':
        'Öğretmen hesabı açın ve sınıfa atayın. Öğretmen kendi telefonunda bu kullanıcı adı, şifre ve PIN ile girer. Öğrenci bilgileri burada görünmez.',
    'admin.teachers': 'Öğretmenler',
    'admin.classes': 'Sınıflar',
    'admin.addTeacher': 'Öğretmen ekle',
    'admin.displayName': 'Ad soyad',
    'admin.addClass': 'Sınıf aç',
    'admin.className': 'Sınıf adı (ör. 3-A)',
    'admin.pickTeachers': 'Sınıfın öğretmenleri',
    'admin.assignTeacher': 'Öğretmen ata',
    'admin.noTeachers': 'Henüz öğretmen yok.',
    'admin.noClasses': 'Henüz sınıf yok.',
    'admin.noneLeft': 'Atanabilecek başka öğretmen yok.',
    'admin.teacherFirst': 'Sınıf açmadan önce öğretmen ekleyin.',
    'admin.saved': 'Kaydedildi.',
    'admin.usernameRule':
        'Kullanıcı adı 3–32 karakter olmalı: yalnızca a-z, 0-9 ve . _ - (ör. ayse.kaya).',
    'admin.passwordRule': 'Şifre en az 8 karakter olmalı.',
    'admin.nameRequired': 'Ad boş olamaz.',
    'admin.pickOne': 'En az bir öğretmen seçin.',
    'admin.usernameTaken': 'Bu kullanıcı adı kullanılıyor.',
    'admin.failed':
        'İşlem yapılamadı. Bilgileri ve hub bağlantısını kontrol edin.',
    'admin.sessionEnded': 'Oturum sona erdi. Yeniden giriş yapın.',
    'common.save': 'Kaydet',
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
    'app.description':
        'تطبيق لمتابعة الطلاب ودعمهم يعمل داخل المدرسة دون إنترنت.',
    'home.chooseLanguage': 'اختر اللغة',
    'home.syncNeedsHub': 'للمزامنة، اتصل أولاً بخادم المدرسة.',
    'home.syncDone': 'تمت المزامنة',
    'home.syncFailed': 'تعذّرت المزامنة؛ لا يمكن الوصول إلى الخادم.',
    'home.syncRejected':
        'تمت المزامنة. لم يقبل الخادم {count} من السجلات وحُذفت من هذا الجهاز '
            '(مثل طالب أُزيل من الصف).',
    'event.invalid':
        'السجل غير صالح: الطالب ليس في قائمة الصف أو المعلومات ناقصة.',
    'hub.discover': 'البحث عن الخادم في الشبكة',
    'hub.discoverNone': 'لم يُعثر على خادم في الشبكة. امسح رمز QR.',
    'hub.discoverFilled':
        'تم ملء العنوان. أدخل البصمة بعد مقارنتها بما يظهر على شاشة الخادم.',
    'hub.title': 'الاتصال بخادم المدرسة',
    'hub.scanQr': 'امسح رمز QR',
    'hub.manual': 'إدخال يدوي',
    'hub.address': 'عنوان الخادم (مثل 192.168.1.20)',
    'hub.fingerprint': 'بصمة الشهادة',
    'hub.connect': 'اتصال',
    'hub.paired': 'تم الاتصال: {school}',
    'hub.fingerprintMismatch':
        'البصمة غير مطابقة. لا تثق بهذا الخادم وأبلغ معلمك.',
    'hub.unreachable':
        'تعذّر الوصول إلى الخادم. تأكد من اتصالك بشبكة Wi-Fi الخاصة بالمدرسة.',
    'hub.invalidQr': 'رمز QR هذا ليس رمز خادم Lumen.',
    'hub.notPaired': 'اتصل أولاً بخادم المدرسة.',
    'auth.username': 'اسم المستخدم',
    'auth.password': 'كلمة المرور',
    'auth.pin': 'رمز PIN',
    'auth.newPin': 'رمز PIN جديد (4–6 أرقام)',
    'auth.repeatPin': 'أعد إدخال رمز PIN',
    'auth.signIn': 'تسجيل الدخول',
    'auth.signOut': 'تسجيل الخروج',
    'auth.invalidCredentials':
        'اسم المستخدم أو كلمة المرور أو رمز PIN غير صحيح.',
    'auth.wrongPin': 'رمز PIN غير صحيح. المحاولات المتبقية: {left}',
    'auth.locked': 'محاولات خاطئة كثيرة. حاول مرة أخرى بعد {minutes} دقائق.',
    'auth.pinMismatch': 'رمزا PIN غير متطابقين.',
    'auth.pinRule': 'يجب أن يتكون رمز PIN من 4–6 أرقام.',
    'auth.inviteCode': 'رمز الدعوة (6 أرقام)',
    'auth.activate': 'تفعيل',
    'auth.inviteInvalid': 'رمز الدعوة غير صالح أو مستخدم أو منتهي الصلاحية.',
    'auth.tooManyAttempts': 'محاولات خاطئة كثيرة. حاول مرة أخرى بعد بضع دقائق.',
    'auth.needsHub': 'لأول تسجيل دخول يجب أن تكون متصلاً بخادم المدرسة.',
    'auth.noAccount': 'لا يوجد حساب مسجّل على هذا الجهاز.',
    'auth.haveInvite': 'لديّ رمز دعوة',
    'auth.otherTeacher': 'تسجيل الدخول بحساب معلم آخر',
    'auth.chooseAccount': 'اختر الحساب',
    'auth.tokenExpiring':
        'ستنتهي جلستك خلال {days} أيام. أعد تسجيل الدخول وأنت على شبكة المدرسة.',
    'auth.tokenExpired':
        'انتهت الجلسة: يلزم تسجيل الدخول مجدداً للمزامنة. يمكنك متابعة استخدام التطبيق.',
    'auth.removed':
        'تمت إزالة هذا الشخص من قائمة الصف؛ وحُذفت بياناته من هذا الجهاز.',
    'kvkk.title': 'حماية البيانات الشخصية',
    'kvkk.notice':
        'يعالج Lumen بيانات الغياب والامتحانات ولقاءات أولياء الأمور داخل المدرسة فقط لدعم تعليم الطالب. تُحفظ البيانات مشفّرة على حاسوب المدرسة وعلى هذا الجهاز ولا تُرسل إلى الإنترنت. يحق لك الاطلاع على بياناتك وتصحيحها وطلب حذفها؛ تواصل مع مدرستك لذلك.',
    'kvkk.accept': 'قرأت وفهمت',
    'role.class': 'الصف: {name}',
    'role.placeholder': 'ستتوفر شاشات هذا القسم في الإصدار القادم.',
    'common.cancel': 'إلغاء',
    'common.continue': 'متابعة',
    'hub.scanHint': 'وجّه الكاميرا إلى رمز QR الظاهر على شاشة حاسوب الخادم.',
    'hub.replaceWarning':
        'هذا الجهاز متصل بخادم مدرسة أخرى. إذا تابعت فستُحذف الحسابات الموجودة على هذا الجهاز.',
    'kvkk.mustAccept': 'للمتابعة، يرجى الموافقة على نص الإشعار.',
    'home.role.admin': 'مدير المدرسة',
    'auth.wrongRole':
        'هذا الحساب ليس لهذا الدخول. يستخدم المعلمون دخول "المعلم"، ويستخدم المدير دخول "مدير المدرسة".',
    'admin.hint':
        'أنشئ حساب المعلم وعيّنه في صف. يدخل المعلم من هاتفه باسم المستخدم وكلمة المرور ورمز PIN هذه. لا تظهر بيانات الطلاب هنا.',
    'admin.teachers': 'المعلمون',
    'admin.classes': 'الصفوف',
    'admin.addTeacher': 'إضافة معلم',
    'admin.displayName': 'الاسم الكامل',
    'admin.addClass': 'إنشاء صف',
    'admin.className': 'اسم الصف (مثل 3-أ)',
    'admin.pickTeachers': 'معلمو الصف',
    'admin.assignTeacher': 'تعيين معلم',
    'admin.noTeachers': 'لا يوجد معلمون بعد.',
    'admin.noClasses': 'لا توجد صفوف بعد.',
    'admin.noneLeft': 'لا يوجد معلم آخر للتعيين.',
    'admin.teacherFirst': 'أضف معلمًا قبل إنشاء صف.',
    'admin.saved': 'تم الحفظ.',
    'admin.usernameRule':
        'يجب أن يتكون اسم المستخدم من 3 إلى 32 حرفًا: a-z و0-9 و. _ - فقط (مثل ayse.kaya).',
    'admin.passwordRule': 'يجب أن تتكون كلمة المرور من 8 أحرف على الأقل.',
    'admin.nameRequired': 'لا يمكن أن يكون الاسم فارغًا.',
    'admin.pickOne': 'اختر معلمًا واحدًا على الأقل.',
    'admin.usernameTaken': 'اسم المستخدم هذا مستخدم بالفعل.',
    'admin.failed': 'تعذر إتمام العملية. تحقق من البيانات ومن الاتصال بالخادم.',
    'admin.sessionEnded': 'انتهت الجلسة. سجّل الدخول مجددًا.',
    'common.save': 'حفظ',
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
    'app.description':
        'A student support app that works inside the school, without the internet.',
    'home.chooseLanguage': 'Choose language',
    'home.syncNeedsHub': 'Connect to the school hub before syncing.',
    'home.syncDone': 'Synced',
    'home.syncFailed': 'Sync failed; the hub cannot be reached.',
    'home.syncRejected':
        'Synced. The hub did not accept {count} record(s); they were removed '
            'from this device (e.g. a student removed from the class).',
    'event.invalid':
        'Invalid record: the student is not on the class list or details are '
            'missing.',
    'hub.discover': 'Find hubs on this network',
    'hub.discoverNone': 'No hub found on this network. Scan the QR code.',
    'hub.discoverFilled':
        'Address filled in. Enter the fingerprint after comparing it with the '
            'hub screen.',
    'hub.title': 'Connect to the school hub',
    'hub.scanQr': 'Scan QR code',
    'hub.manual': 'Enter manually',
    'hub.address': 'Hub address (e.g. 192.168.1.20)',
    'hub.fingerprint': 'Certificate fingerprint',
    'hub.connect': 'Connect',
    'hub.paired': 'Connected: {school}',
    'hub.fingerprintMismatch':
        'The fingerprint does not match. Do not trust this hub and tell your teacher.',
    'hub.unreachable':
        'The hub cannot be reached. Make sure you are on the school Wi-Fi.',
    'hub.invalidQr': 'This QR code is not a Lumen hub code.',
    'hub.notPaired': 'Connect to the school hub first.',
    'auth.username': 'Username',
    'auth.password': 'Password',
    'auth.pin': 'PIN',
    'auth.newPin': 'New PIN (4–6 digits)',
    'auth.repeatPin': 'Repeat PIN',
    'auth.signIn': 'Sign in',
    'auth.signOut': 'Sign out',
    'auth.invalidCredentials': 'Username, password or PIN is incorrect.',
    'auth.wrongPin': 'Wrong PIN. Attempts left: {left}',
    'auth.locked': 'Too many wrong attempts. Try again in {minutes} minutes.',
    'auth.pinMismatch': 'The PINs do not match.',
    'auth.pinRule': 'The PIN must be 4–6 digits.',
    'auth.inviteCode': 'Invitation code (6 digits)',
    'auth.activate': 'Activate',
    'auth.inviteInvalid': 'The invitation code is invalid, used or expired.',
    'auth.tooManyAttempts':
        'Too many wrong attempts. Try again in a few minutes.',
    'auth.needsHub': 'The first sign-in needs a connection to the school hub.',
    'auth.noAccount': 'There is no account on this device.',
    'auth.haveInvite': 'I have an invitation code',
    'auth.otherTeacher': 'Sign in with another teacher account',
    'auth.chooseAccount': 'Choose an account',
    'auth.tokenExpiring':
        'Your session ends in {days} days. Sign in again while on the school network.',
    'auth.tokenExpired':
        'Session expired: sign in again to sync. You can keep using the app.',
    'auth.removed':
        'This person was removed from the class list; their data on this device was deleted.',
    'kvkk.title': 'Personal data protection',
    'kvkk.notice':
        'Lumen processes attendance, exam and parent-meeting data inside the school only to support the student\'s education. Data is stored encrypted on the school computer and on this device and is never sent to the internet. You have the right to see, correct and request deletion of your data; contact your school for this.',
    'kvkk.accept': 'I have read and understood',
    'role.class': 'Class: {name}',
    'role.placeholder':
        'The screens for this section are coming in the next version.',
    'common.cancel': 'Cancel',
    'common.continue': 'Continue',
    'hub.scanHint':
        'Point the camera at the QR code on the hub computer\'s screen.',
    'hub.replaceWarning':
        'This device is connected to another school\'s hub. If you continue, the accounts on this device will be deleted.',
    'kvkk.mustAccept': 'Please confirm the notice to continue.',
    'home.role.admin': 'School administrator',
    'auth.wrongRole':
        'This account is not for this sign-in. Teachers use "Teacher"; the principal uses "School administrator".',
    'admin.hint':
        'Create teacher accounts and assign them to classes. Teachers sign in on their own phone with this username, password and PIN. Student data is not shown here.',
    'admin.teachers': 'Teachers',
    'admin.classes': 'Classes',
    'admin.addTeacher': 'Add teacher',
    'admin.displayName': 'Full name',
    'admin.addClass': 'Create class',
    'admin.className': 'Class name (e.g. 3-A)',
    'admin.pickTeachers': 'Class teachers',
    'admin.assignTeacher': 'Assign teacher',
    'admin.noTeachers': 'No teachers yet.',
    'admin.noClasses': 'No classes yet.',
    'admin.noneLeft': 'No other teacher to assign.',
    'admin.teacherFirst': 'Add a teacher before creating a class.',
    'admin.saved': 'Saved.',
    'admin.usernameRule':
        'Username must be 3–32 characters: only a-z, 0-9 and . _ - (e.g. ayse.kaya).',
    'admin.passwordRule': 'Password must be at least 8 characters.',
    'admin.nameRequired': 'Name cannot be empty.',
    'admin.pickOne': 'Choose at least one teacher.',
    'admin.usernameTaken': 'This username is already taken.',
    'admin.failed':
        'Could not complete. Check the details and the hub connection.',
    'admin.sessionEnded': 'Session ended. Please sign in again.',
    'common.save': 'Save',
  },
};
