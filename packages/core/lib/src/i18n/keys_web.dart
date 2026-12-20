/// Web öğretmen masaüstü metinleri (Adım 7).
///
/// Sahibi: A bilgisayarı (bkz. CODEOWNERS). Bu alandaki yeni metinler
/// yalnızca bu dosyaya, üç dilde birden eklenir; `i18n_test.dart` denetler.
/// Anahtarlar `web.` ile başlar.
library;

abstract final class WebKeys {
  static const title = 'web.title';
  static const myClasses = 'web.myClasses';
  static const noClasses = 'web.noClasses';
  static const colClass = 'web.col.class';
  static const colStudents = 'web.col.students';
  static const colPending = 'web.col.pending';
  static const colStudent = 'web.col.student';
  static const colOverall = 'web.col.overall';
  static const colReason = 'web.col.reason';
  static const colScore = 'web.col.score';
  static const tabRisk = 'web.tab.risk';
  static const tabAttendance = 'web.tab.attendance';
  static const attDate = 'web.att.date';
  static const attAllPresent = 'web.att.allPresent';
  static const attCopyLastWeek = 'web.att.copyLastWeek';
  static const attPresent = 'web.att.present';
  static const attAbsent = 'web.att.absent';
  static const attSave = 'web.att.save';
  static const attSaved = 'web.att.saved';
  static const attNothing = 'web.att.nothing';
  static const pendingCount = 'web.pendingCount';
  static const classNoStudents = 'web.classNoStudents';
  static const firstLogin = 'web.firstLogin';
  static const firstLoginHint = 'web.firstLoginHint';
  static const pinLogin = 'web.pinLogin';
  static const savedAccounts = 'web.savedAccounts';
  static const hubChanged = 'web.hubChanged';
  static const offlineReady = 'web.offlineReady';
  static const offlinePending = 'web.offlinePending';
  static const offlineDisabled = 'web.offlineDisabled';
  static const offlineFailed = 'web.offlineFailed';
  static const absenceDays = 'web.absenceDays';
  static const examAverage = 'web.examAverage';
  static const meetingCount = 'web.meetingCount';
  static const syncSummary = 'web.syncSummary';
  static const working = 'web.working';
  static const storageWiped = 'web.storageWiped';
  static const rosterInvalid = 'web.rosterInvalid';
  static const termInfo = 'web.termInfo';
  static const tabExams = 'web.tab.exams';
  static const tabSms = 'web.tab.sms';
  static const refresh = 'web.refresh';
  static const smsPickTitle = 'web.sms.pickTitle';
  static const smsPickConfirm = 'web.sms.pickConfirm';
  static const smsDraftsCreated = 'web.sms.draftsCreated';
  static const smsSkippedTitle = 'web.sms.skippedTitle';
  static const smsApproveTitle = 'web.sms.approveTitle';
  static const smsTo = 'web.sms.to';
  static const smsSegments = 'web.sms.segments';
  static const smsRejected = 'web.sms.rejected';
  static const examImport = 'web.exam.import';
  static const examImportHint = 'web.exam.importHint';
  static const examTemplate = 'web.exam.template';
  static const examFileUnreadable = 'web.exam.fileUnreadable';
  static const examFileEmpty = 'web.exam.fileEmpty';
  static const examImported = 'web.exam.imported';
  static const examDate = 'web.exam.date';
  static const examResults = 'web.exam.results';
  static const examNameColumn = 'web.exam.nameColumn';
  static const examScoreColumn = 'web.exam.scoreColumn';
  static const examColumnN = 'web.exam.columnN';
  static const examLine = 'web.exam.line';
  static const examFileName = 'web.exam.fileName';
  static const examRowStatus = 'web.exam.rowStatus';
  static const examChooseStudent = 'web.exam.chooseStudent';
  static const examRowOk = 'web.exam.rowOk';
  static const examRowUnmatched = 'web.exam.rowUnmatched';
  static const examRowAmbiguous = 'web.exam.rowAmbiguous';
  static const examRowEmpty = 'web.exam.rowEmpty';
  static const examRowDuplicate = 'web.exam.rowDuplicate';
  static const examRowExcluded = 'web.exam.rowExcluded';
  static const examExclude = 'web.exam.exclude';
  static const examInclude = 'web.exam.include';
  static const examReady = 'web.exam.ready';
  static const examFixRows = 'web.exam.fixRows';
  static const examNothing = 'web.exam.nothing';
  static const examSave = 'web.exam.save';
  static const reportButton = 'web.report.button';
  static const reportWarning = 'web.report.warning';
  static const reportPrint = 'web.report.print';
  static const reportTitle = 'web.report.title';
  static const reportTeacher = 'web.report.teacher';
  static const reportTerm = 'web.report.term';
  static const reportDate = 'web.report.date';
  static const reportCounts = 'web.report.counts';
  static const reportPrivacy = 'web.report.privacy';
  static const lumenButton = 'web.lumen.button';
  static const lumenHint = 'web.lumen.hint';
  static const lumenNeedsHubSync = 'web.lumen.needsHubSync';
  static const lumenNoCommonClass = 'web.lumen.noCommonClass';
  static const lumenWorkerFailed = 'web.lumen.workerFailed';
  static const lumenCreate = 'web.lumen.create';
  static const lumenExported = 'web.lumen.exported';
  static const tabAi = 'web.tab.ai';
  static const aiTitle = 'web.ai.title';
  static const aiHint = 'web.ai.hint';
  static const aiSource = 'web.ai.source';
  static const aiStatusOn = 'web.ai.statusOn';
  static const aiStatusOff = 'web.ai.statusOff';
  static const aiStatusNotReady = 'web.ai.statusNotReady';
  static const aiCopy = 'web.ai.copy';
  static const aiCopied = 'web.ai.copied';
  static const aiNotShared = 'web.ai.notShared';
  static const aiRejected = 'web.ai.rejected';
  static const aiSuggestions = 'web.ai.suggestions';
  static const aiForGuardian = 'web.ai.forGuardian';
  static const aiPatterns = 'web.ai.patterns';
  static const aiLanguage = 'web.ai.language';
  static const aiLessonTitle = 'web.ai.lessonTitle';
  static const aiText = 'web.ai.text';
  static const aiRun = 'web.ai.run';
  static const aiTextRequired = 'web.ai.textRequired';
  static const aiTextTooLong = 'web.ai.textTooLong';
  static const aiTargetLanguage = 'web.ai.targetLanguage';
  static const setupLink = 'web.setup.link';
  static const setupTitle = 'web.setup.title';
  static const setupAdminLogin = 'web.setup.adminLogin';
  static const setupAdminHint = 'web.setup.adminHint';
  static const setupIntro = 'web.setup.intro';
  static const setupDoneTitle = 'web.setup.doneTitle';
  static const setupDoneText = 'web.setup.doneText';
  static const setupNext = 'web.setup.next';
  static const setupBack = 'web.setup.back';
  static const setupExit = 'web.setup.exit';
  static const setupClassTeachers = 'web.setup.classTeachers';
  static const setupTeacherCount = 'web.setup.teacherCount';
  static const tabMembers = 'web.tab.members';
  static const membersHint = 'web.members.hint';
  static const membersStudents = 'web.members.students';
  static const membersGuardians = 'web.members.guardians';
  static const membersRenewInvite = 'web.members.renewInvite';
  static const membersEdit = 'web.members.edit';
  static const membersPhone = 'web.members.phone';
  static const membersPhoneSet = 'web.members.phoneSet';
  static const membersPhoneDelete = 'web.members.phoneDelete';
  static const membersPhoneNone = 'web.members.phoneNone';
  static const membersInvalidPhone = 'web.members.invalidPhone';
  static const membersRejected = 'web.members.rejected';
}

const Map<String, String> webTr = {
  'web.title': 'Lumen Öğretmen Masaüstü',
  'web.myClasses': 'Sınıflarım',
  'web.noClasses': 'Bu hesaba atanmış sınıf yok.',
  'web.col.class': 'Sınıf',
  'web.col.students': 'Öğrenci',
  'web.col.pending': 'Bekleyen kayıt',
  'web.col.student': 'Öğrenci',
  'web.col.overall': 'Genel',
  'web.col.reason': 'Açıklama',
  'web.col.score': 'Skor',
  'web.tab.risk': 'Risk ışıkları',
  'web.tab.attendance': 'Toplu yoklama',
  'web.att.date': 'Tarih: {date}',
  'web.att.allPresent': 'Tümü geldi',
  'web.att.copyLastWeek': 'Geçen haftadan kopyala',
  'web.att.present': 'Geldi',
  'web.att.absent': 'Gelmedi',
  'web.att.save': 'Yoklamayı kaydet',
  'web.att.saved':
      '{count} kayıt kaydedildi. Bir sonraki eşitlemede hub\'a gider.',
  'web.att.nothing': 'Değişiklik yok.',
  'web.pendingCount': 'Hub\'a gitmemiş kayıt: {count}',
  'web.classNoStudents':
      'Bu sınıfta henüz öğrenci yok. Öğrencileri "Üyeler" sekmesinden ekleyin.',
  'web.firstLogin': 'İlk giriş',
  'web.firstLoginHint':
      'İlk giriş için okul hub\'ına bağlı olmalısınız. Sonraki girişler '
          'internet ve hub olmadan, yalnızca PIN ile yapılır.',
  'web.pinLogin': 'PIN ile giriş',
  'web.savedAccounts': 'Bu bilgisayardaki hesaplar',
  'web.hubChanged':
      'Bu tarayıcı başka bir okul hub\'ına bağlı. Güvenlik için giriş '
          'reddedildi; okul yöneticinize haber verin.',
  'web.offlineReady': 'Çevrimdışı kullanıma hazır',
  'web.offlinePending': 'Çevrimdışı kullanım hazırlanıyor…',
  'web.offlineDisabled':
      'Güvenli bağlantı (HTTPS) yok: çevrimdışı mod kapalı. Uygulamayı '
          'hub adresinden https:// ile açın.',
  'web.offlineFailed':
      'Tarayıcı çevrimdışı önbelleği kuramadı: hub kapalıyken sayfa '
          'açılmayabilir. Chrome veya Edge ile, gizli pencere dışında açın.',
  'web.absenceDays': '{days} gün',
  'web.examAverage': 'Ort. {average}',
  'web.meetingCount': '{count} görüşme',
  'web.syncSummary': 'Eşitlendi: {sent} kayıt gönderildi, {received} alındı.',
  'web.working': 'Lütfen bekleyin…',
  'web.storageWiped':
      'Bu tarayıcıdaki şifreli veriler okunamadı ve silindi. Hub\'a bağlıyken '
          'yeniden giriş yapın.',
  'web.rosterInvalid':
      'Sınıf listesinin imzası doğrulanamadı. Bu veriye güvenilmez; okul '
          'yöneticinize haber verin.',
  'web.termInfo': 'Dönem: {start} – {end}',
  'web.tab.exams': 'Sınavlar',
  'web.tab.sms': 'SMS',
  'web.refresh': 'Yenile',
  'web.sms.pickTitle': 'SMS hazırlanacak öğrenciler',
  'web.sms.pickConfirm': 'Taslak hazırla',
  'web.sms.draftsCreated':
      '{count} taslak hazırlandı; her biri onayınızı bekliyor.',
  'web.sms.skippedTitle': 'Hazırlanamayanlar',
  'web.sms.approveTitle': 'Bu mesaj gönderilsin mi?',
  'web.sms.to': 'Öğrenci: {student} · Veli numarası: {phone}',
  'web.sms.segments': 'Bu mesaj {count} SMS olarak gider.',
  'web.sms.rejected': 'Hub işlemi kabul etmedi ({code}). Kuyruğu yenileyin.',
  'web.exam.import': 'Dosyadan not al (CSV, Excel)',
  'web.exam.importHint':
      'Bir sınavın notlarını tablo dosyasından alın: bir sütunda öğrenci adı, bir sütunda not. Kaydetmeden önce her satırı görürsünüz.',
  'web.exam.template': 'Şablonu indir',
  'web.exam.fileUnreadable':
      'Dosya okunamadı. CSV ya da Excel (.xlsx) dosyası seçin.',
  'web.exam.fileEmpty': 'Dosyada satır yok.',
  'web.exam.imported': '{count} not kaydedildi; hub\'a bağlanınca iletilecek.',
  'web.exam.date': 'Tarih',
  'web.exam.results': 'Notlar',
  'web.exam.nameColumn': 'Ad sütunu:',
  'web.exam.scoreColumn': 'Not',
  'web.exam.columnN': '{n}. sütun',
  'web.exam.line': 'Satır',
  'web.exam.fileName': 'Dosyadaki ad',
  'web.exam.rowStatus': 'Durum',
  'web.exam.chooseStudent': 'Öğrenci seçin',
  'web.exam.rowOk': 'Hazır',
  'web.exam.rowUnmatched':
      'Bu adda öğrenci yok; listeden seçin ya da satırı çıkarın.',
  'web.exam.rowAmbiguous':
      'Bu ada birden çok öğrenci uyuyor; hangisi olduğunu seçin.',
  'web.exam.rowEmpty': 'Not boş: sınava girmedi sayılır, kayıt yazılmaz.',
  'web.exam.rowDuplicate': 'Bu öğrenci başka bir satırda da var.',
  'web.exam.rowExcluded': 'Çıkarıldı',
  'web.exam.exclude': 'Satırı çıkar',
  'web.exam.include': 'Satırı geri al',
  'web.exam.ready': '{count} not kaydedilmeye hazır.',
  'web.exam.fixRows': 'Kırmızı satırları düzeltin ya da çıkarın.',
  'web.exam.nothing': 'Kaydedilecek not yok.',
  'web.exam.save': 'Notları kaydet',
  'web.report.button': 'Sınıf raporu (yazdır / PDF)',
  'web.report.warning':
      'Rapor öğrencilerin kişisel verilerini içerir. Yazdırma penceresinde "PDF olarak kaydet"i seçebilirsiniz; dosyayı ve kâğıdı güvenli saklayın, paylaşmayın.',
  'web.report.print': 'Yazdır',
  'web.report.title': 'Sınıf raporu',
  'web.report.teacher': 'Öğretmen',
  'web.report.term': 'Dönem',
  'web.report.date': 'Rapor tarihi',
  'web.report.counts':
      '{students} öğrenci: {red} kırmızı, {yellow} sarı, {green} yeşil',
  'web.report.privacy':
      'Kişisel veri içerir. Güvenli saklayın; işiniz bitince imha edin.',
  'web.lumen.button': 'Dosyayla aktar',
  'web.lumen.hint':
      'Hub yokken kayıtlarınızı başka bir öğretmen cihazıyla parolalı .lumen dosyasıyla paylaşın. Alınan kayıtlar hub\'a ilk bağlantıda iletilir.',
  'web.lumen.needsHubSync':
      'Göndermek için önce bu tarayıcıyı bir kez hub ile eşitleyin.',
  'web.lumen.noCommonClass': 'Bu dosyada sizin sınıflarınızdan biri yok.',
  'web.lumen.workerFailed':
      'Şifreleme bileşeni yüklenemedi. Sayfayı yenileyin; sorun sürerse yöneticinize haber verin.',
  'web.lumen.create': 'Dosyayı oluştur ve indir',
  'web.lumen.exported':
      '.lumen dosyası indirildi. Parolayı dosyayla aynı yoldan göndermeyin.',
  'web.tab.ai': 'Yapay zekâ',
  'web.ai.title': 'Yapay zekâ önerileri',
  'web.ai.hint':
      'Hub bağlantısı gerekir. Çıktılar saklanmaz; öğrenciye veya veliye kendiliğinden gitmez.',
  'web.ai.source': 'Kaynak: {source}',
  'web.ai.statusOn': 'Hub modeli açık ({model}).',
  'web.ai.statusOff': 'Hub modeli kapalı; öneriler şablondan hazırlanır.',
  'web.ai.statusNotReady':
      'Hub modeli şu an hazır değil; öneriler şablondan hazırlanır.',
  'web.ai.copy': 'Kopyala',
  'web.ai.copied': 'Panoya kopyalandı.',
  'web.ai.notShared':
      'Bu metin veliye otomatik gitmez; isterseniz kopyalayıp kendiniz paylaşın.',
  'web.ai.rejected': 'Hub isteği kabul etmedi ({code}).',
  'web.ai.suggestions': 'Öneriler',
  'web.ai.forGuardian': 'Veli için sade açıklama',
  'web.ai.patterns': 'Örüntüler',
  'web.ai.language': 'Dil',
  'web.ai.lessonTitle': 'Başlık (isteğe bağlı)',
  'web.ai.text': 'Metin',
  'web.ai.run': 'Hazırla',
  'web.ai.textRequired': 'Metin girin.',
  'web.ai.textTooLong': 'Metin en fazla {max} karakter olabilir.',
  'web.ai.targetLanguage': 'Hedef dil',
  'web.setup.link': 'Okul kurulumu (müdür)',
  'web.setup.title': 'Okul kurulum sihirbazı',
  'web.setup.adminLogin': 'Müdür girişi',
  'web.setup.adminHint':
      'Okul yöneticisi hesabıyla girin. Hub bağlantısı gerekir. Bu tarayıcıya hiçbir şey kaydedilmez; sayfa kapanınca oturum biter.',
  'web.setup.intro':
      'Öğretmen hesaplarını açın, sınıfları kurun ve öğretmenleri atayın. Öğrenci bilgileri burada görünmez.',
  'web.setup.doneTitle': 'Sonraki adımlar',
  'web.setup.doneText':
      'Her öğretmen web masaüstüne ya da telefonuna kendi kullanıcı adı, şifresi ve PIN\'iyle girer. Sınıf ekranındaki "Üyeler" sekmesinden öğrencileri ve velileri ekler, davet kodlarını dağıtır.',
  'web.setup.next': 'İleri',
  'web.setup.back': 'Geri',
  'web.setup.exit': 'Kurulumdan çık',
  'web.setup.classTeachers': 'Öğretmen: {names}',
  'web.setup.teacherCount': '{teachers} öğretmen, {classes} sınıf',
  'web.tab.members': 'Üyeler',
  'web.members.hint':
      'Öğrenci ve velileri buradan ekleyin. Değişiklik hub\'a hemen gider; hub bağlantısı gerekir.',
  'web.members.students': 'Öğrenciler',
  'web.members.guardians': 'Veliler',
  'web.members.renewInvite': 'Yeni davet kodu',
  'web.members.edit': 'Dil ve iletişim',
  'web.members.phone': 'Telefon (ör. 0532 123 45 67)',
  'web.members.phoneSet': 'Numara kaydet',
  'web.members.phoneDelete': 'Numarayı sil',
  'web.members.phoneNone': 'Numara yok',
  'web.members.invalidPhone': 'Numara geçersiz.',
  'web.members.rejected': 'Hub işlemi kabul etmedi ({code}).',
};

const Map<String, String> webAr = {
  'web.title': 'لومن – سطح مكتب المعلم',
  'web.myClasses': 'صفوفي',
  'web.noClasses': 'لا توجد صفوف مخصصة لهذا الحساب.',
  'web.col.class': 'الصف',
  'web.col.students': 'الطلاب',
  'web.col.pending': 'سجلات بانتظار الإرسال',
  'web.col.student': 'الطالب',
  'web.col.overall': 'الإجمالي',
  'web.col.reason': 'التوضيح',
  'web.col.score': 'الدرجة',
  'web.tab.risk': 'إشارات الخطر',
  'web.tab.attendance': 'الحضور الجماعي',
  'web.att.date': 'التاريخ: {date}',
  'web.att.allPresent': 'الجميع حاضر',
  'web.att.copyLastWeek': 'نسخ من الأسبوع الماضي',
  'web.att.present': 'حاضر',
  'web.att.absent': 'غائب',
  'web.att.save': 'حفظ الحضور',
  'web.att.saved': 'تم حفظ {count} سجل. سيُرسل إلى الخادم في المزامنة التالية.',
  'web.att.nothing': 'لا توجد تغييرات.',
  'web.pendingCount': 'سجلات لم تُرسل إلى الخادم: {count}',
  'web.classNoStudents':
      'لا يوجد طلاب في هذا الصف بعد. أضف الطلاب من تبويب "الأعضاء".',
  'web.firstLogin': 'الدخول الأول',
  'web.firstLoginHint':
      'يجب أن تكون متصلاً بخادم المدرسة للدخول الأول. بعد ذلك يتم الدخول '
          'برمز PIN فقط، دون إنترنت أو خادم.',
  'web.pinLogin': 'الدخول برمز PIN',
  'web.savedAccounts': 'الحسابات على هذا الحاسوب',
  'web.hubChanged':
      'هذا المتصفح مرتبط بخادم مدرسة آخر. رُفض الدخول حفاظاً على الأمان؛ '
          'أبلغ إدارة المدرسة.',
  'web.offlineReady': 'جاهز للعمل دون اتصال',
  'web.offlinePending': 'يجري تجهيز العمل دون اتصال…',
  'web.offlineDisabled':
      'لا يوجد اتصال آمن (HTTPS): وضع العمل دون اتصال معطّل. افتح التطبيق '
          'من عنوان الخادم عبر https://.',
  'web.offlineFailed':
      'تعذّر على المتصفح تجهيز التخزين للعمل دون اتصال: قد لا تُفتح الصفحة '
          'عندما يكون الخادم مغلقًا. افتحها في Chrome أو Edge خارج نافذة التصفح الخفي.',
  'web.absenceDays': '{days} يوم',
  'web.examAverage': 'المعدل {average}',
  'web.meetingCount': '{count} لقاء',
  'web.syncSummary': 'تمت المزامنة: أُرسل {sent} سجل واستُلم {received}.',
  'web.working': 'يرجى الانتظار…',
  'web.storageWiped':
      'تعذرت قراءة البيانات المشفرة في هذا المتصفح فحُذفت. سجّل الدخول من '
          'جديد وأنت متصل بالخادم.',
  'web.rosterInvalid':
      'تعذر التحقق من توقيع قائمة الصف. لا يمكن الوثوق بهذه البيانات؛ أبلغ '
          'إدارة المدرسة.',
  'web.termInfo': 'الفصل الدراسي: {start} – {end}',
  'web.tab.exams': 'الاختبارات',
  'web.tab.sms': 'الرسائل القصيرة',
  'web.refresh': 'تحديث',
  'web.sms.pickTitle': 'الطلاب الذين ستُعدّ لهم رسائل',
  'web.sms.pickConfirm': 'إعداد المسودات',
  'web.sms.draftsCreated': 'تم إعداد {count} مسودة؛ كل منها ينتظر موافقتك.',
  'web.sms.skippedTitle': 'لم يتم الإعداد',
  'web.sms.approveTitle': 'هل تُرسل هذه الرسالة؟',
  'web.sms.to': 'الطالب: {student} · رقم ولي الأمر: {phone}',
  'web.sms.segments': 'ستُرسل هذه الرسالة على شكل {count} رسائل قصيرة.',
  'web.sms.rejected': 'لم يقبل الخادم العملية ({code}). حدّث القائمة.',
  'web.exam.import': 'استيراد الدرجات من ملف (CSV، Excel)',
  'web.exam.importHint':
      'استورد درجات اختبار من ملف جدول: عمود لاسم الطالب وعمود للدرجة. سترى كل صف قبل الحفظ.',
  'web.exam.template': 'تنزيل القالب',
  'web.exam.fileUnreadable':
      'تعذّرت قراءة الملف. اختر ملف CSV أو Excel ‏(.xlsx).',
  'web.exam.fileEmpty': 'لا توجد صفوف في الملف.',
  'web.exam.imported': 'تم حفظ {count} درجة؛ ستُرسل عند الاتصال بالخادم.',
  'web.exam.date': 'التاريخ',
  'web.exam.results': 'الدرجات',
  'web.exam.nameColumn': 'عمود الاسم:',
  'web.exam.scoreColumn': 'الدرجة',
  'web.exam.columnN': 'العمود {n}',
  'web.exam.line': 'الصف',
  'web.exam.fileName': 'الاسم في الملف',
  'web.exam.rowStatus': 'الحالة',
  'web.exam.chooseStudent': 'اختر الطالب',
  'web.exam.rowOk': 'جاهز',
  'web.exam.rowUnmatched':
      'لا يوجد طالب بهذا الاسم؛ اختر من القائمة أو أزل الصف.',
  'web.exam.rowAmbiguous': 'يطابق هذا الاسم أكثر من طالب؛ اختر الطالب الصحيح.',
  'web.exam.rowEmpty':
      'الدرجة فارغة: يُعدّ غائبًا عن الاختبار ولا يُسجَّل شيء.',
  'web.exam.rowDuplicate': 'هذا الطالب موجود في صف آخر أيضًا.',
  'web.exam.rowExcluded': 'مستبعد',
  'web.exam.exclude': 'إزالة الصف',
  'web.exam.include': 'إعادة الصف',
  'web.exam.ready': '{count} درجة جاهزة للحفظ.',
  'web.exam.fixRows': 'صحّح الصفوف الحمراء أو أزلها.',
  'web.exam.nothing': 'لا توجد درجات للحفظ.',
  'web.exam.save': 'حفظ الدرجات',
  'web.report.button': 'تقرير الصف (طباعة / PDF)',
  'web.report.warning':
      'يحتوي التقرير على بيانات شخصية للطلاب. يمكنك اختيار "حفظ بتنسيق PDF" في نافذة الطباعة؛ احفظ الملف والورق بأمان ولا تشاركهما.',
  'web.report.print': 'طباعة',
  'web.report.title': 'تقرير الصف',
  'web.report.teacher': 'المعلم',
  'web.report.term': 'الفصل الدراسي',
  'web.report.date': 'تاريخ التقرير',
  'web.report.counts':
      '{students} طالبًا: {red} أحمر، {yellow} أصفر، {green} أخضر',
  'web.report.privacy':
      'يحتوي على بيانات شخصية. احفظه بأمان وأتلفه عند الانتهاء.',
  'web.lumen.button': 'النقل عبر ملف',
  'web.lumen.hint':
      'عند عدم توفر الخادم، شارك سجلاتك مع جهاز معلم آخر عبر ملف ‎.lumen‎ محمي بكلمة مرور. تُرسل السجلات المستلمة إلى الخادم عند أول اتصال.',
  'web.lumen.needsHubSync':
      'لكي ترسل، زامن هذا المتصفح مع الخادم مرة واحدة أولًا.',
  'web.lumen.noCommonClass': 'لا يحتوي هذا الملف على أي من صفوفك.',
  'web.lumen.workerFailed':
      'تعذّر تحميل مكوّن التشفير. حدّث الصفحة؛ وإن استمرت المشكلة أبلغ المسؤول.',
  'web.lumen.create': 'إنشاء الملف وتنزيله',
  'web.lumen.exported':
      'تم تنزيل ملف ‎.lumen‎. لا ترسل كلمة المرور بالطريقة نفسها التي ترسل بها الملف.',
  'web.tab.ai': 'الذكاء الاصطناعي',
  'web.ai.title': 'اقتراحات الذكاء الاصطناعي',
  'web.ai.hint':
      'يلزم الاتصال بالخادم المحلي. لا تُحفظ النتائج ولا تُرسل إلى الطالب أو ولي الأمر تلقائيًا.',
  'web.ai.source': 'المصدر: {source}',
  'web.ai.statusOn': 'نموذج الخادم المحلي يعمل ({model}).',
  'web.ai.statusOff': 'نموذج الخادم المحلي متوقف؛ تُعدّ الاقتراحات من القوالب.',
  'web.ai.statusNotReady':
      'نموذج الخادم المحلي غير جاهز الآن؛ تُعدّ الاقتراحات من القوالب.',
  'web.ai.copy': 'نسخ',
  'web.ai.copied': 'تم النسخ.',
  'web.ai.notShared':
      'لا يُرسل هذا النص إلى ولي الأمر تلقائيًا؛ يمكنك نسخه ومشاركته بنفسك.',
  'web.ai.rejected': 'لم يقبل الخادم الطلب ({code}).',
  'web.ai.suggestions': 'اقتراحات',
  'web.ai.forGuardian': 'شرح مبسّط لولي الأمر',
  'web.ai.patterns': 'أنماط',
  'web.ai.language': 'اللغة',
  'web.ai.lessonTitle': 'العنوان (اختياري)',
  'web.ai.text': 'النص',
  'web.ai.run': 'إعداد',
  'web.ai.textRequired': 'أدخل النص.',
  'web.ai.textTooLong': 'يجب ألا يتجاوز النص {max} حرف.',
  'web.ai.targetLanguage': 'اللغة الهدف',
  'web.setup.link': 'إعداد المدرسة (المدير)',
  'web.setup.title': 'معالج إعداد المدرسة',
  'web.setup.adminLogin': 'دخول المدير',
  'web.setup.adminHint':
      'ادخل بحساب مدير المدرسة. يلزم الاتصال بالخادم المحلي. لا يُحفظ شيء في هذا المتصفح، وتنتهي الجلسة عند إغلاق الصفحة.',
  'web.setup.intro':
      'أنشئ حسابات المعلمين والفصول وعيّن المعلمين. لا تظهر بيانات الطلاب هنا.',
  'web.setup.doneTitle': 'الخطوات التالية',
  'web.setup.doneText':
      'يدخل كل معلم إلى سطح المكتب على الويب أو إلى هاتفه باسم المستخدم وكلمة المرور والرمز الخاص به، ثم يضيف الطلاب وأولياء الأمور من تبويب "الأعضاء" ويوزّع رموز الدعوة.',
  'web.setup.next': 'التالي',
  'web.setup.back': 'رجوع',
  'web.setup.exit': 'الخروج من الإعداد',
  'web.setup.classTeachers': 'المعلم: {names}',
  'web.setup.teacherCount': '{teachers} معلم، {classes} فصل',
  'web.tab.members': 'الأعضاء',
  'web.members.hint':
      'أضف الطلاب وأولياء الأمور من هنا. يصل التغيير إلى الخادم فورًا؛ يلزم الاتصال بالخادم المحلي.',
  'web.members.students': 'الطلاب',
  'web.members.guardians': 'أولياء الأمور',
  'web.members.renewInvite': 'رمز دعوة جديد',
  'web.members.edit': 'اللغة والتواصل',
  'web.members.phone': 'الهاتف (مثلًا 0532 123 45 67)',
  'web.members.phoneSet': 'حفظ الرقم',
  'web.members.phoneDelete': 'حذف الرقم',
  'web.members.phoneNone': 'لا يوجد رقم',
  'web.members.invalidPhone': 'الرقم غير صالح.',
  'web.members.rejected': 'لم يقبل الخادم العملية ({code}).',
};

const Map<String, String> webEn = {
  'web.title': 'Lumen Teacher Desktop',
  'web.myClasses': 'My classes',
  'web.noClasses': 'No classes are assigned to this account.',
  'web.col.class': 'Class',
  'web.col.students': 'Students',
  'web.col.pending': 'Pending records',
  'web.col.student': 'Student',
  'web.col.overall': 'Overall',
  'web.col.reason': 'Explanation',
  'web.col.score': 'Score',
  'web.tab.risk': 'Risk lights',
  'web.tab.attendance': 'Bulk attendance',
  'web.att.date': 'Date: {date}',
  'web.att.allPresent': 'All present',
  'web.att.copyLastWeek': 'Copy from last week',
  'web.att.present': 'Present',
  'web.att.absent': 'Absent',
  'web.att.save': 'Save attendance',
  'web.att.saved':
      '{count} records saved. They go to the hub at the next sync.',
  'web.att.nothing': 'No changes.',
  'web.pendingCount': 'Records not yet sent to the hub: {count}',
  'web.classNoStudents':
      'This class has no students yet. Add them in the "Members" tab.',
  'web.firstLogin': 'First sign-in',
  'web.firstLoginHint':
      'The first sign-in needs the school hub. After that you sign in with '
          'your PIN only, without internet or hub.',
  'web.pinLogin': 'Sign in with PIN',
  'web.savedAccounts': 'Accounts on this computer',
  'web.hubChanged':
      'This browser is linked to another school hub. Sign-in was refused for '
          'security; tell your school administrator.',
  'web.offlineReady': 'Ready for offline use',
  'web.offlinePending': 'Preparing offline use…',
  'web.offlineDisabled':
      'No secure connection (HTTPS): offline mode is off. Open the app from '
          'the hub address with https://.',
  'web.offlineFailed':
      'The browser could not set up the offline cache: the page may not open '
          'while the hub is off. Open it in Chrome or Edge, not in a private '
          'window.',
  'web.absenceDays': '{days} days',
  'web.examAverage': 'Avg. {average}',
  'web.meetingCount': '{count} meetings',
  'web.syncSummary': 'Synced: {sent} records sent, {received} received.',
  'web.working': 'Please wait…',
  'web.storageWiped':
      'The encrypted data in this browser could not be read and was deleted. '
          'Sign in again while connected to the hub.',
  'web.rosterInvalid':
      'The class list signature could not be verified. This data cannot be '
          'trusted; tell your school administrator.',
  'web.termInfo': 'Term: {start} – {end}',
  'web.tab.exams': 'Exams',
  'web.tab.sms': 'SMS',
  'web.refresh': 'Refresh',
  'web.sms.pickTitle': 'Students to prepare SMS for',
  'web.sms.pickConfirm': 'Prepare drafts',
  'web.sms.draftsCreated':
      '{count} drafts prepared; each one waits for your approval.',
  'web.sms.skippedTitle': 'Not prepared',
  'web.sms.approveTitle': 'Send this message?',
  'web.sms.to': 'Student: {student} · Guardian number: {phone}',
  'web.sms.segments': 'This message is sent as {count} SMS.',
  'web.sms.rejected':
      'The hub did not accept this ({code}). Refresh the queue.',
  'web.exam.import': 'Import scores from file (CSV, Excel)',
  'web.exam.importHint':
      'Import one exam\'s scores from a spreadsheet: one column with the student name, one with the score. You see every row before saving.',
  'web.exam.template': 'Download template',
  'web.exam.fileUnreadable':
      'The file could not be read. Choose a CSV or Excel (.xlsx) file.',
  'web.exam.fileEmpty': 'The file has no rows.',
  'web.exam.imported':
      '{count} scores saved; they are sent when the hub is reachable.',
  'web.exam.date': 'Date',
  'web.exam.results': 'Scores',
  'web.exam.nameColumn': 'Name column:',
  'web.exam.scoreColumn': 'Score',
  'web.exam.columnN': 'Column {n}',
  'web.exam.line': 'Row',
  'web.exam.fileName': 'Name in file',
  'web.exam.rowStatus': 'Status',
  'web.exam.chooseStudent': 'Choose student',
  'web.exam.rowOk': 'Ready',
  'web.exam.rowUnmatched':
      'No student with this name; choose one or remove the row.',
  'web.exam.rowAmbiguous':
      'More than one student has this name; choose the right one.',
  'web.exam.rowEmpty':
      'Score is empty: counted as not taken, nothing is saved.',
  'web.exam.rowDuplicate': 'This student is also in another row.',
  'web.exam.rowExcluded': 'Removed',
  'web.exam.exclude': 'Remove row',
  'web.exam.include': 'Restore row',
  'web.exam.ready': '{count} scores ready to save.',
  'web.exam.fixRows': 'Fix or remove the rows in red.',
  'web.exam.nothing': 'There are no scores to save.',
  'web.exam.save': 'Save scores',
  'web.report.button': 'Class report (print / PDF)',
  'web.report.warning':
      'The report contains students\' personal data. In the print window you can choose "Save as PDF"; keep the file and paper safe and do not share them.',
  'web.report.print': 'Print',
  'web.report.title': 'Class report',
  'web.report.teacher': 'Teacher',
  'web.report.term': 'Term',
  'web.report.date': 'Report date',
  'web.report.counts':
      '{students} students: {red} red, {yellow} yellow, {green} green',
  'web.report.privacy':
      'Contains personal data. Keep it safe and destroy it when done.',
  'web.lumen.button': 'Transfer by file',
  'web.lumen.hint':
      'When the hub is unavailable, share your records with another teacher device using a password-protected .lumen file. Received records are sent to the hub at the next connection.',
  'web.lumen.needsHubSync':
      'To send, first sync this browser with the hub once.',
  'web.lumen.noCommonClass': 'This file contains none of your classes.',
  'web.lumen.workerFailed':
      'The encryption component could not be loaded. Reload the page; if it persists, tell your administrator.',
  'web.lumen.create': 'Create and download file',
  'web.lumen.exported':
      'The .lumen file was downloaded. Do not send the password the same way as the file.',
  'web.tab.ai': 'AI',
  'web.ai.title': 'AI suggestions',
  'web.ai.hint':
      'Needs the hub. Outputs are not stored and never go to the student or guardian on their own.',
  'web.ai.source': 'Source: {source}',
  'web.ai.statusOn': 'Hub model is on ({model}).',
  'web.ai.statusOff': 'Hub model is off; suggestions come from templates.',
  'web.ai.statusNotReady':
      'Hub model is not ready; suggestions come from templates.',
  'web.ai.copy': 'Copy',
  'web.ai.copied': 'Copied to clipboard.',
  'web.ai.notShared':
      'This text is not sent to the guardian automatically; copy it and share it yourself if you wish.',
  'web.ai.rejected': 'The hub did not accept the request ({code}).',
  'web.ai.suggestions': 'Suggestions',
  'web.ai.forGuardian': 'Plain explanation for the guardian',
  'web.ai.patterns': 'Patterns',
  'web.ai.language': 'Language',
  'web.ai.lessonTitle': 'Title (optional)',
  'web.ai.text': 'Text',
  'web.ai.run': 'Prepare',
  'web.ai.textRequired': 'Enter the text.',
  'web.ai.textTooLong': 'The text can be at most {max} characters.',
  'web.ai.targetLanguage': 'Target language',
  'web.setup.link': 'School setup (principal)',
  'web.setup.title': 'School setup wizard',
  'web.setup.adminLogin': 'Principal sign-in',
  'web.setup.adminHint':
      'Sign in with the school administrator account. Needs the hub. Nothing is stored in this browser; the session ends when the page closes.',
  'web.setup.intro':
      'Create teacher accounts, set up classes and assign teachers. Student data is not shown here.',
  'web.setup.doneTitle': 'Next steps',
  'web.setup.doneText':
      'Each teacher signs in to the web desktop or their phone with their own username, password and PIN, then adds students and guardians in the class "Members" tab and hands out invite codes.',
  'web.setup.next': 'Next',
  'web.setup.back': 'Back',
  'web.setup.exit': 'Leave setup',
  'web.setup.classTeachers': 'Teacher: {names}',
  'web.setup.teacherCount': '{teachers} teachers, {classes} classes',
  'web.tab.members': 'Members',
  'web.members.hint':
      'Add students and guardians here. Changes go to the hub at once; the hub must be reachable.',
  'web.members.students': 'Students',
  'web.members.guardians': 'Guardians',
  'web.members.renewInvite': 'New invite code',
  'web.members.edit': 'Language and contact',
  'web.members.phone': 'Phone (e.g. 0532 123 45 67)',
  'web.members.phoneSet': 'Save number',
  'web.members.phoneDelete': 'Delete number',
  'web.members.phoneNone': 'No number',
  'web.members.invalidPhone': 'The number is not valid.',
  'web.members.rejected': 'The hub did not accept the change ({code}).',
};
