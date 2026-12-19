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
};
