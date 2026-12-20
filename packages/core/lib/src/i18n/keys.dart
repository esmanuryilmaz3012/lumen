/// Ortak i18n anahtarları ve Katman 1 metinleri (§5.1, ADR-012).
///
/// Tüm istemciler aynı anahtarları kullanır. Her anahtar üç dilde bulunmalıdır;
/// `i18n_test.dart` bunu denetler.
library;

import 'keys_sms_ai.dart';
import 'keys_web.dart';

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
  static const smsLengthWarning = 'sms.lengthWarning';

  /// Sayılı ifadeler (`countKey` ile `.one/.two/.few/.many/.other`, ADR-045).
  static const smsCountParts = 'sms.length.parts';
  static const smsCountChars = 'sms.length.chars';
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
  static const adminRiskTitle = 'admin.risk.title';
  static const adminRiskStudents = 'admin.risk.students';
  static const adminRiskPeriod = 'admin.risk.period';
  static const adminRiskNote = 'admin.risk.note';
  static const adminRiskEmpty = 'admin.risk.empty';
  static const adminRiskRetry = 'admin.risk.retry';
  static const adminRiskUnavailable = 'admin.risk.unavailable';
  static const commonSave = 'common.save';

  // Hub olmadan aktarım (ADR-016)
  static const transferTitle = 'transfer.title';
  static const transferHint = 'transfer.hint';
  static const transferQrReceive = 'transfer.qrReceive';
  static const transferQrReceiveHint = 'transfer.qrReceiveHint';
  static const transferQrSend = 'transfer.qrSend';
  static const transferQrSendHint = 'transfer.qrSendHint';
  static const transferFileExport = 'transfer.fileExport';
  static const transferFileExportHint = 'transfer.fileExportHint';
  static const transferFileImport = 'transfer.fileImport';
  static const transferFileImportHint = 'transfer.fileImportHint';
  static const transferNeedsHubSync = 'transfer.needsHubSync';
  static const transferShowKey = 'transfer.showKey';
  static const transferScanFrames = 'transfer.scanFrames';
  static const transferScanKey = 'transfer.scanKey';
  static const transferShowFrames = 'transfer.showFrames';
  static const transferFrame = 'transfer.frame';
  static const transferTooBig = 'transfer.tooBig';
  static const transferProgress = 'transfer.progress';
  static const transferDone = 'transfer.done';
  static const transferPassword = 'transfer.password';
  static const transferPasswordRepeat = 'transfer.passwordRepeat';
  static const transferPasswordRule = 'transfer.passwordRule';
  static const transferPasswordMismatch = 'transfer.passwordMismatch';
  static const transferPasswordWarning = 'transfer.passwordWarning';
  static const transferCreateFile = 'transfer.createFile';
  static const transferPickFile = 'transfer.pickFile';
  static const transferOpen = 'transfer.open';
  static const transferWorking = 'transfer.working';
  static const transferSender = 'transfer.sender';
  static const transferNewRecords = 'transfer.newRecords';
  static const transferConfirm = 'transfer.confirm';
  static const transferImported = 'transfer.imported';
  static const transferRejected = 'transfer.rejected';
  static const transferWrongPassword = 'transfer.wrongPassword';
  static const transferWrongCode = 'transfer.wrongCode';
  static const transferNotLumen = 'transfer.notLumen';
  static const transferUntrusted = 'transfer.untrusted';
  static const transferExpired = 'transfer.expired';
  static const transferNotTeacher = 'transfer.notTeacher';
  static const transferNoCommonClass = 'transfer.noCommonClass';
  static const transferInvalid = 'transfer.invalid';

  // Öğretmen ekranları (Adım 6, ADR-018)
  static const riskOverall = 'risk.overall';
  static const riskValueNoData = 'risk.value.noData';
  static const riskValueAbsence = 'risk.value.absence';
  static const riskValueExam = 'risk.value.exam';
  static const riskValueMeeting = 'risk.value.meeting';
  static const commonDelete = 'common.delete';
  static const commonSaved = 'common.saved';
  static const commonEmpty = 'common.empty';
  static const teacherClasses = 'teacher.classes';
  static const teacherStudentCount = 'teacher.studentCount';
  static const teacherClassRisk = 'teacher.classRisk';
  static const teacherNoStudents = 'teacher.noStudents';
  static const teacherPending = 'teacher.pending';
  static const teacherAttendance = 'teacher.attendance';
  static const teacherExams = 'teacher.exams';
  static const attendanceDate = 'attendance.date';
  static const attendancePresent = 'attendance.present';
  static const attendanceAbsent = 'attendance.absent';
  static const attendanceUnmarked = 'attendance.unmarked';
  static const attendanceMarked = 'attendance.marked';
  static const attendanceAllPresent = 'attendance.allPresent';
  static const attendanceCopyLastWeek = 'attendance.copyLastWeek';
  static const attendanceLastWeekEmpty = 'attendance.lastWeekEmpty';
  static const attendanceNothingToSave = 'attendance.nothingToSave';
  static const examNew = 'exam.new';
  static const examTitle = 'exam.title';
  static const examMaxScore = 'exam.maxScore';
  static const examNone = 'exam.none';
  static const examUntitled = 'exam.untitled';
  static const examEntries = 'exam.entries';
  static const examScoreInvalid = 'exam.scoreInvalid';
  static const examTitleRequired = 'exam.titleRequired';
  static const examMaxInvalid = 'exam.maxInvalid';
  static const profileAttendance = 'profile.attendance';
  static const profileExams = 'profile.exams';
  static const profileMeetings = 'profile.meetings';
  static const meetingAdd = 'meeting.add';
  static const meetingGuardian = 'meeting.guardian';
  static const meetingNoGuardian = 'meeting.noGuardian';
  static const meetingNote = 'meeting.note';
  static const meetingNoteHint = 'meeting.noteHint';
  static const meetingDeleteConfirm = 'meeting.deleteConfirm';

  // Öğretmen: öğrenci/veli, davet, rıza, içerik (Adım 6, ADR-018)
  static const rosterRejected = 'roster.rejected';
  static const teacherStudents = 'teacher.students';
  static const teacherContent = 'teacher.content';
  static const membersNeedsHub = 'members.needsHub';
  static const membersAddStudent = 'members.addStudent';
  static const membersAddGuardian = 'members.addGuardian';
  static const membersName = 'members.name';
  static const membersNameRequired = 'members.nameRequired';
  static const membersLinked = 'members.linked';
  static const membersLinkedRequired = 'members.linkedRequired';
  static const membersLanguage = 'members.language';
  static const membersContact = 'members.contact';
  static const membersContactApp = 'members.contactApp';
  static const membersContactSms = 'members.contactSms';
  static const membersRemove = 'members.remove';
  static const membersRemoveConfirm = 'members.removeConfirm';
  static const membersGuardianOf = 'members.guardianOf';
  static const membersNoStudentsYet = 'members.noStudentsYet';
  static const inviteTitle = 'invite.title';
  static const inviteInstructions = 'invite.instructions';
  static const inviteExpires = 'invite.expires';
  static const inviteOnce = 'invite.once';
  static const inviteSmsNone = 'invite.smsNone';
  static const inviteDone = 'invite.done';
  static const consentLabel = 'consent.label';
  static const consentFor = 'consent.for';
  static const consentGiven = 'consent.given';
  static const consentNone = 'consent.none';
  static const profileGuardians = 'profile.guardians';
  static const contentAssignments = 'content.assignments';
  static const contentNotes = 'content.notes';
  static const contentAddAssignment = 'content.addAssignment';
  static const contentAddNote = 'content.addNote';
  static const contentTitle = 'content.title';
  static const contentTitleRequired = 'content.titleRequired';
  static const contentBody = 'content.body';
  static const contentDue = 'content.due';
  static const contentYoutube = 'content.youtube';
  static const contentYoutubeInvalid = 'content.youtubeInvalid';
  static const contentOpen = 'content.open';
  static const contentOpenFailed = 'content.openFailed';
  static const contentDeleteConfirm = 'content.deleteConfirm';
  // Öğrenci ve veli ekranları, Katman 1 açıklamalar, kaynak etiketi (Adım 10, ADR-019)
  static const explainAbsenceSummary = 'explain.absence.summary';
  static const explainAbsenceRising = 'explain.absence.rising';
  static const explainAbsenceFalling = 'explain.absence.falling';
  static const explainAbsenceSteady = 'explain.absence.steady';
  static const explainExamNone = 'explain.exam.none';
  static const explainExamAverage = 'explain.exam.average';
  static const explainExamDrop = 'explain.exam.drop';
  static const explainExamRise = 'explain.exam.rise';
  static const explainExamStable = 'explain.exam.stable';
  static const sourceLabel = 'source.label';
  static const memberDataAsOf = 'member.dataAsOf';
  static const memberNeverSynced = 'member.neverSynced';
  static const memberNoAssignments = 'member.noAssignments';
  static const memberNoNotes = 'member.noNotes';
  static const memberNoStudents = 'member.noStudents';
  static const studentAbsenceTitle = 'student.absenceTitle';
  static const studentAbsenceDays = 'student.absenceDays';
  static const studentAllowanceLeft = 'student.allowanceLeft';
  static const guardianChild = 'guardian.child';
  static const guardianAbsenceAnalysis = 'guardian.absenceAnalysis';
  static const guardianTermAbsence = 'guardian.termAbsence';
  static const guardianTwoWeeks = 'guardian.twoWeeks';
  static const guardianAbsenceDates = 'guardian.absenceDates';
  static const guardianExams = 'guardian.exams';
  static const guardianExamScore = 'guardian.examScore';
  static const guardianNoExams = 'guardian.noExams';
  static const simpleRiskTitle = 'simpleRisk.title';
  // Öğretmen: SMS kuyruğu ve veli numarası ekranı (Adım 10, ADR-019)
  static const teacherSms = 'teacher.sms';
  static const smsNeedsHub = 'smsScreen.needsHub';
  static const smsReload = 'smsScreen.reload';
  static const smsPickTitle = 'smsScreen.pickTitle';
  static const smsPickHint = 'smsScreen.pickHint';
  static const smsPrepare = 'smsScreen.prepare';
  static const smsCreated = 'smsScreen.created';
  static const smsSkippedTitle = 'smsScreen.skippedTitle';
  static const smsTo = 'smsScreen.to';
  static const smsLength = 'smsScreen.length';
  static const smsApproveTitle = 'smsScreen.approveTitle';
  static const smsPhones = 'smsScreen.phones';
  static const smsPhoneNone = 'smsScreen.phoneNone';
  static const smsPhoneEdit = 'smsScreen.phoneEdit';
  static const smsPhoneDelete = 'smsScreen.phoneDelete';
  static const smsPhoneHint = 'smsScreen.phoneHint';
  static const smsPhoneDeleted = 'smsScreen.phoneDeleted';
  static const smsStatusChanged = 'smsScreen.statusChanged';

  // YZ notu (ADR-020)
  static const teacherAi = 'teacher.ai';
  static const aiTitle = 'aiScreen.title';
  static const aiNeedsHub = 'aiScreen.needsHub';
  static const aiTaskLabel = 'aiScreen.task';
  static const aiLanguage = 'aiScreen.language';
  static const aiGenerate = 'aiScreen.generate';
  static const aiTeacherOnly = 'aiScreen.teacherOnly';
  static const aiTeacherSummary = 'aiScreen.teacherSummary';
  static const aiSuggestions = 'aiScreen.suggestions';
  static const aiPatterns = 'aiScreen.patterns';
  static const aiReasons = 'aiScreen.reasons';
  static const aiEdit = 'aiScreen.edit';
  static const aiAudience = 'aiScreen.audience';
  static const aiAudienceGuardian = 'aiScreen.audienceGuardian';
  static const aiAudienceBoth = 'aiScreen.audienceBoth';
  static const aiShare = 'aiScreen.share';
  static const aiConfirmTitle = 'aiScreen.confirmTitle';
  static const aiConfirmNote = 'aiScreen.confirmNote';
  static const aiShared = 'aiScreen.shared';
  static const aiForbidden = 'aiScreen.forbidden';
  static const aiEmpty = 'aiScreen.empty';
  static const aiSharedNotes = 'aiScreen.sharedNotes';
  static const aiNoNotes = 'aiScreen.noNotes';
  static const aiUndo = 'aiScreen.undo';
  static const aiUndoConfirm = 'aiScreen.undoConfirm';
  static const aiNoteTitle = 'aiNote.title';
  static const aiNoteApproved = 'aiNote.approved';

  // Yedek hub kurtarması (ADR-021)
  static const syncRecovered = 'home.syncRecovered';
  static const syncRecoveryTitle = 'home.syncRecoveryTitle';
  static const syncRecoveryNote = 'home.syncRecoveryNote';
  static const syncRecoveryMissing = 'home.syncRecoveryMissing';
  static const commonClose = 'common.close';
}

/// Dil kodu → (anahtar → metin). Parametreler `{ad}` biçimindedir.
///
/// Metinler üç alana bölünür (bkz. CODEOWNERS): bu dosya E bilgisayarının,
/// `keys_web.dart` A'nın, `keys_sms_ai.dart` Ş'nin. Aynı anahtar iki yerde
/// olursa sabit harita derlenmez.
const Map<String, Map<String, String>> translations = {
  'tr': {..._coreTr, ...webTr, ...smsAiTr},
  'ar': {..._coreAr, ...webAr, ...smsAiAr},
  'en': {..._coreEn, ...webEn, ...smsAiEn},
};

const Map<String, String> _coreTr = {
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
  'sms.lengthWarning': 'Mesaj {segments} SMS olarak gidecek ({units}).',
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
  'auth.inviteInvalid': 'Davet kodu geçersiz, kullanılmış veya süresi dolmuş.',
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
      'Öğretmen hesabı açın ve sınıfa atayın. Öğretmen kendi telefonunda bu kullanıcı adı, şifre ve PIN ile girer. Öğrencilerin yalnızca risk ışıklarını görürsünüz.',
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
  'admin.risk.title': 'Sınıfların risk durumu',
  'admin.risk.students': 'Öğrenci sayısı: {count}',
  'admin.risk.period': 'Dönem {start} – {end} · {asOf} tarihine göre',
  'admin.risk.note':
      'Işıklar devamsızlık, sınav ortalaması ve görüşme sayısından bu telefonda hesaplanır. Ham kayıtlar ve veli bilgileri gösterilmez; bu ekran telefona kaydedilmez.',
  'admin.risk.empty': 'Bu sınıfta öğrenci yok.',
  'admin.risk.retry': 'Yeniden dene',
  'admin.risk.unavailable':
      'Bu hub risk görünümünü henüz desteklemiyor. Hub güncellenince burada görünür.',
  'common.save': 'Kaydet',
  'transfer.title': 'Hub olmadan eşitle',
  'transfer.hint':
      'Hub yokken kayıtları başka bir öğretmen telefonuyla QR veya dosya ile paylaşın. Kayıtlar hub\'a ilk bağlantıda iletilir.',
  'transfer.qrReceive': 'QR ile al',
  'transfer.qrReceiveHint': 'Bu telefon kayıtları alır.',
  'transfer.qrSend': 'QR ile gönder',
  'transfer.qrSendHint': 'Bu telefondaki kayıtlar diğer telefona gösterilir.',
  'transfer.fileExport': 'Dosyaya aktar',
  'transfer.fileExportHint':
      'Parolalı .lumen dosyası: USB, Bluetooth veya mesajla taşınır.',
  'transfer.fileImport': 'Dosyadan al',
  'transfer.fileImportHint': '.lumen dosyasını açar.',
  'transfer.needsHubSync':
      'Göndermek için önce bu telefonu bir kez hub ile eşitleyin.',
  'transfer.showKey': '1. Gönderen telefon bu kodu okusun.',
  'transfer.scanFrames': '2. Gönderenin karelerini oku',
  'transfer.scanKey': 'Alıcı telefondaki kodu okutun.',
  'transfer.showFrames':
      'Alıcı telefon tüm kareleri okuyana kadar ekranı ona doğru tutun.',
  'transfer.frame': 'Kare {i}/{n}',
  'transfer.tooBig':
      'Bu aktarım uzun sürebilir ({n} kare). Dosya yolu daha hızlıdır.',
  'transfer.progress': '{done}/{total} kare okundu',
  'transfer.done': 'Bitti',
  'transfer.password': 'Dosya parolası',
  'transfer.passwordRepeat': 'Parolayı tekrar girin',
  'transfer.passwordRule':
      'Parola en az 10 karakter olmalı; aaaaaaaaaa veya 1234567890 gibi basit diziler olmaz.',
  'transfer.passwordMismatch': 'Parolalar aynı değil.',
  'transfer.passwordWarning':
      'Parolayı dosyayla aynı yoldan göndermeyin; yüz yüze ya da telefonla söyleyin.',
  'transfer.createFile': 'Dosyayı oluştur ve paylaş',
  'transfer.pickFile': 'Dosya seç',
  'transfer.open': 'Aç',
  'transfer.working': 'Hazırlanıyor…',
  'transfer.sender': 'Gönderen: {name}',
  'transfer.newRecords': '{count} yeni kayıt',
  'transfer.confirm': 'İçe aktar',
  'transfer.imported': '{count} kayıt alındı.',
  'transfer.rejected': '{count} kayıt kurala uymadığı için alınmadı.',
  'transfer.wrongPassword': 'Parola yanlış ya da dosya bozuk.',
  'transfer.wrongCode': 'Bu kod bir Lumen alıcı kodu değil.',
  'transfer.notLumen': 'Seçilen dosya bir .lumen dosyası değil.',
  'transfer.untrusted': 'Gönderen bu okulun hub\'ı tarafından tanınmıyor.',
  'transfer.expired':
      'Gönderenin izninin süresi dolmuş; gönderen önce hub ile eşitlemeli.',
  'transfer.notTeacher': 'Gönderen bu sınıfın öğretmeni değil.',
  'transfer.noCommonClass': 'Bu telefonla ortak sınıf yok.',
  'transfer.invalid': 'Veri okunamadı. Yeniden deneyin.',
  'risk.overall': 'Genel durum',
  'risk.value.noData': 'VERİ YOK',
  'risk.value.absence': '{days} gün',
  'risk.value.exam': 'ort. {avg}',
  'risk.value.meeting': '{count} görüşme',
  'common.delete': 'Sil',
  'common.saved': 'Kaydedildi. Sonraki eşitlemede hub\'a gider.',
  'common.empty': 'Kayıt yok.',
  'teacher.classes': 'Sınıflarım',
  'teacher.studentCount': '{count} öğrenci',
  'teacher.classRisk': '{red} kırmızı · {yellow} sarı',
  'teacher.noStudents': 'Bu sınıfta henüz öğrenci yok.',
  'teacher.pending': '{count} kayıt eşitlenmeyi bekliyor',
  'teacher.attendance': 'Yoklama',
  'teacher.exams': 'Sınavlar',
  'attendance.date': 'Tarih: {date}',
  'attendance.present': 'Geldi',
  'attendance.absent': 'Gelmedi',
  'attendance.unmarked': 'İşaretlenmedi',
  'attendance.marked': '{done}/{total} işaretlendi',
  'attendance.allPresent': 'Tümünü geldi',
  'attendance.copyLastWeek': 'Geçen haftadan kopyala',
  'attendance.lastWeekEmpty': 'Geçen hafta bu gün için kayıt yok.',
  'attendance.nothingToSave': 'Kaydedilecek değişiklik yok.',
  'exam.new': 'Yeni sınav',
  'exam.title': 'Sınav adı',
  'exam.maxScore': 'En yüksek puan',
  'exam.none': 'Henüz sınav girilmedi.',
  'exam.untitled': 'Sınav ({date})',
  'exam.entries': '{count} not · en yüksek {max}',
  'exam.scoreInvalid': 'Not 0 ile {max} arasında olmalı.',
  'exam.titleRequired': 'Sınav adını yazın.',
  'exam.maxInvalid': 'En yüksek puan 0\'dan büyük olmalı.',
  'profile.attendance': 'Son yoklamalar',
  'profile.exams': 'Sınav notları',
  'profile.meetings': 'Veli görüşmeleri',
  'meeting.add': 'Görüşme ekle',
  'meeting.guardian': 'Veli',
  'meeting.noGuardian': 'Veli seçilmedi',
  'meeting.note': 'Kısa not (isteğe bağlı)',
  'meeting.noteHint': 'Sağlık, aile durumu gibi hassas bilgi yazmayın.',
  'meeting.deleteConfirm': 'Bu görüşme silinsin mi?',
  'roster.rejected': 'Hub bu değişikliği kabul etmedi. Bilgileri kontrol edin.',
  'teacher.students': 'Öğrenciler ve veliler',
  'teacher.content': 'İçerik',
  'members.needsHub':
      'Öğrenci veya veli eklemek ve çıkarmak için hub bağlantısı gerekir.',
  'members.addStudent': 'Öğrenci ekle',
  'members.addGuardian': 'Veli ekle',
  'members.name': 'Ad soyad',
  'members.nameRequired': 'Adı yazın.',
  'members.linked': 'Bağlı öğrenci(ler)',
  'members.linkedRequired': 'En az bir öğrenci seçin.',
  'members.language': 'Veli dili',
  'members.contact': 'İletişim tercihi',
  'members.contactApp': 'Veli uygulaması',
  'members.contactSms': 'SMS ile bilgilendir',
  'members.remove': 'Sınıftan çıkar',
  'members.removeConfirm':
      '{name} sınıftan çıkarılsın mı? Onun cihazlarındaki sınıf verisi de silinir.',
  'members.guardianOf': 'Velisi olduğu: {names}',
  'members.noStudentsYet': 'Veli eklemek için önce öğrenci ekleyin.',
  'invite.title': 'Davet kodu',
  'invite.instructions':
      '{name} uygulamayı açıp kendi rolünü seçer ve bu kodu girer.',
  'invite.expires': 'Son geçerlilik: {date}',
  'invite.once': 'Kod yalnızca şimdi gösterilir; not alın.',
  'invite.smsNone': 'Bu veli SMS ile bilgilendirilir; uygulama kodu üretilmez.',
  'invite.done': 'Tamam',
  'consent.label': 'SMS ve bilgilendirme için veli rızası',
  'consent.for': '{student} için',
  'content.assignments': 'Ödevler',
  'content.notes': 'Ders notları',
  'content.addAssignment': 'Ödev ekle',
  'content.addNote': 'Ders notu ekle',
  'content.title': 'Başlık',
  'content.titleRequired': 'Başlığı yazın.',
  'content.body': 'Metin',
  'content.due': 'Teslim: {date}',
  'content.youtube': 'YouTube linki (isteğe bağlı)',
  'content.youtubeInvalid': 'Yalnızca YouTube linki kabul edilir.',
  'content.open': 'Aç',
  'content.openFailed': 'Link açılamadı; internet bağlantısını kontrol edin.',
  'content.deleteConfirm': 'Bu kayıt silinsin mi?',
  'consent.given': 'Rıza var',
  'consent.none': 'Rıza yok',
  'profile.guardians': 'Veliler ve rıza',
  'explain.absence.summary':
      'Bu dönem {days} gün devamsızlık var; kalan hak {left} gün.',
  'explain.absence.rising': 'Son iki haftada artış var.',
  'explain.absence.falling': 'Son iki haftada azalma var.',
  'explain.absence.steady': 'Son iki hafta, önceki iki haftayla aynı.',
  'explain.exam.none': 'Bu dönem sınav sonucu yok.',
  'explain.exam.average': 'Bu dönem {count} sınavın ortalaması %{avg}.',
  'explain.exam.drop': 'Son sınavda bir öncekine göre {points} puan düşüş var.',
  'explain.exam.rise': 'Son sınavda bir öncekine göre {points} puan artış var.',
  'explain.exam.stable': 'Son sınav bir öncekine yakın.',
  'source.label': 'Kaynak: {source}',
  'member.dataAsOf': 'Bilgiler şu tarihe kadar günceldir: {date}',
  'member.neverSynced': 'Henüz eşitleme yapılmadı; bilgiler eksik olabilir.',
  'member.noAssignments': 'Ödev yok.',
  'member.noNotes': 'Ders notu yok.',
  'member.noStudents': 'Bağlı öğrenci bulunamadı. Eşitlemeyi deneyin.',
  'student.absenceTitle': 'Devamsızlık',
  'student.absenceDays': '{days} gün gelmedin',
  'student.allowanceLeft': 'Kalan hakkın: {days} gün',
  'guardian.child': 'Öğrenci',
  'guardian.absenceAnalysis': 'Devamsızlık analizi',
  'guardian.termAbsence': 'Bu dönem: {days} gün · Kalan hak: {left} gün',
  'guardian.twoWeeks':
      'Son iki hafta: {last} gün · Önceki iki hafta: {prev} gün',
  'guardian.absenceDates': 'Devamsız günler: {dates}',
  'guardian.exams': 'Sınav sonuçları',
  'guardian.examScore': '{score} / {max} · %{percent}',
  'guardian.noExams': 'Sınav sonucu yok.',
  'simpleRisk.title': 'Durumun',
  'teacher.sms': 'Veliye SMS',
  'smsScreen.needsHub':
      'SMS kuyruğu ve veli numaraları hub\'dadır. Hub\'a bağlanınca açılır.',
  'smsScreen.reload': 'Yenile',
  'smsScreen.pickTitle': 'SMS hazırlanacak öğrenciler',
  'smsScreen.pickHint':
      'Sarı ve kırmızı ışıklı öğrenciler seçili gelir. Mesaj risk şablonundan hazırlanır; onaylamadan gönderilmez.',
  'smsScreen.prepare': 'Hazırla',
  'smsScreen.created': '{count} taslak hazırlandı; onayınızı bekliyor.',
  'smsScreen.skippedTitle': 'Hazırlanamayanlar',
  'smsScreen.to': '{student} · velisi: {guardian}',
  'smsScreen.length': '{units} · {segments}',
  'smsScreen.approveTitle': 'Bu mesaj veliye gönderilsin mi?',
  'smsScreen.phones': 'Veli numaraları (SMS ile bilgilendirilen)',
  'smsScreen.phoneNone': 'Numara yok',
  'smsScreen.phoneEdit': 'Numara gir',
  'smsScreen.phoneDelete': 'Numarayı sil',
  'smsScreen.phoneHint':
      'Numara yalnızca hub\'a kaydedilir; bu telefonda saklanmaz ve yalnızca gizlenmiş hali görünür.',
  'smsScreen.phoneDeleted': 'Numara silindi.',
  'smsScreen.statusChanged': 'Durum: {status}',
  'teacher.ai': 'YZ önerisi',
  'aiScreen.title': 'YZ önerisi: {name}',
  'aiScreen.needsHub':
      'YZ önerileri hub\'da hazırlanır. Hub\'a bağlanınca kullanılabilir; paylaşılmış notlar aşağıda.',
  'aiScreen.task': 'Görev',
  'aiScreen.language': 'Not dili',
  'aiScreen.generate': 'Öneri hazırla',
  'aiScreen.teacherOnly':
      'Bu liste yalnızca size gösterilir; öğrenciye veya veliye gönderilmez.',
  'aiScreen.teacherSummary': 'Yalnızca sizin için özet',
  'aiScreen.suggestions': 'Öneriler',
  'aiScreen.patterns': 'Gözlenen örüntüler',
  'aiScreen.reasons': 'Konuşurken sorulabilecek olası nedenler',
  'aiScreen.edit': 'Paylaşılacak metin (düzenleyebilirsiniz)',
  'aiScreen.audience': 'Kimler görsün?',
  'aiScreen.audienceGuardian': 'Yalnızca veli',
  'aiScreen.audienceBoth': 'Öğrenci ve veli',
  'aiScreen.share': 'Onayla ve paylaş',
  'aiScreen.confirmTitle': 'Bu not paylaşılsın mı?',
  'aiScreen.confirmNote':
      'Onayladığınız metin bir sonraki eşitlemede şu kişilere gider: {audience}.',
  'aiScreen.shared': 'Not kaydedildi; bir sonraki eşitlemede gönderilecek.',
  'aiScreen.forbidden':
      'Metinde sağlık veya aile durumuyla ilgili bir ifade var ("{term}"). Bu tür bilgiler paylaşılmaz; lütfen metni değiştirin.',
  'aiScreen.empty': 'Paylaşılacak metin boş olamaz.',
  'aiScreen.sharedNotes': 'Paylaşılan notlar',
  'aiScreen.noNotes': 'Henüz paylaşılan not yok.',
  'aiScreen.undo': 'Geri al',
  'aiScreen.undoConfirm':
      'Bu not geri alınsın mı? Bir sonraki eşitlemede öğrenci ve veli cihazından da kalkar.',
  'aiNote.title': 'Öğretmeninizden notlar',
  'aiNote.approved': 'Öğretmen onayladı · {date}',
  'home.syncRecovered':
      'Hub yedekten açılmış; bu telefondaki {count} kayıt hub\'a geri yüklendi.',
  'home.syncRecoveryTitle': 'Yedek hub\'a aktarılamayan kayıtlar',
  'home.syncRecoveryNote':
      'Bu kayıtlar telefonda duruyor, silinmedi. Okul yöneticisine bildirin.',
  'home.syncRecoveryMissing':
      'Şu sınıfların kayıtları yedek hub\'a aktarılamadı: {classes}. Kayıtlar bu telefonda saklanıyor; okul yöneticisine bildirin.',
  'common.close': 'Kapat',
  'sms.length.parts.one': '{n} parça',
  'sms.length.parts.two': '{n} parça',
  'sms.length.parts.few': '{n} parça',
  'sms.length.parts.many': '{n} parça',
  'sms.length.parts.other': '{n} parça',
  'sms.length.chars.one': '{n} karakter',
  'sms.length.chars.two': '{n} karakter',
  'sms.length.chars.few': '{n} karakter',
  'sms.length.chars.many': '{n} karakter',
  'sms.length.chars.other': '{n} karakter',
};

const Map<String, String> _coreAr = {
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
  'sms.lengthWarning': 'سيتم إرسال الرسالة في {segments} ({units}).',
  'sms.noConsent':
      'لا يمكن إضافة رسالة إلى قائمة الانتظار دون موافقة وليّ الأمر.',
  'auth.notInRoster': 'هذا الشخص غير مدرج في قائمة الصف؛ لا يمكن تسجيل الدخول.',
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
  'auth.invalidCredentials': 'اسم المستخدم أو كلمة المرور أو رمز PIN غير صحيح.',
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
      'أنشئ حساب المعلم وعيّنه في صف. يدخل المعلم من هاتفه باسم المستخدم وكلمة المرور ورمز PIN هذه. ترى إشارات الخطر للطلاب فقط.',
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
  'admin.risk.title': 'حالة الخطر في الصفوف',
  'admin.risk.students': 'عدد الطلاب: {count}',
  'admin.risk.period': 'الفصل الدراسي {start} – {end} · حتى تاريخ {asOf}',
  'admin.risk.note':
      'تُحسب الإشارات على هذا الهاتف من الغياب ومتوسط الاختبارات وعدد اللقاءات. لا تُعرض السجلات الأصلية ولا بيانات أولياء الأمور، ولا تُحفظ هذه الشاشة على الهاتف.',
  'admin.risk.empty': 'لا يوجد طلاب في هذا الصف.',
  'admin.risk.retry': 'أعد المحاولة',
  'admin.risk.unavailable':
      'لا يدعم هذا الخادم عرض الخطر بعد. سيظهر هنا بعد تحديث الخادم.',
  'common.save': 'حفظ',
  'transfer.title': 'المزامنة بدون الخادم',
  'transfer.hint':
      'عند عدم توفر الخادم، شارك السجلات مع هاتف معلم آخر عبر رمز QR أو ملف. تُرسل السجلات إلى الخادم عند أول اتصال.',
  'transfer.qrReceive': 'استلام عبر QR',
  'transfer.qrReceiveHint': 'يستلم هذا الهاتف السجلات.',
  'transfer.qrSend': 'إرسال عبر QR',
  'transfer.qrSendHint': 'تُعرض سجلات هذا الهاتف على الهاتف الآخر.',
  'transfer.fileExport': 'تصدير إلى ملف',
  'transfer.fileExportHint':
      'ملف .lumen محمي بكلمة مرور: يُنقل عبر USB أو Bluetooth أو رسالة.',
  'transfer.fileImport': 'استيراد من ملف',
  'transfer.fileImportHint': 'يفتح ملف .lumen.',
  'transfer.needsHubSync':
      'للإرسال، زامن هذا الهاتف مع الخادم مرة واحدة أولًا.',
  'transfer.showKey': '1. ليقرأ الهاتف المرسل هذا الرمز.',
  'transfer.scanFrames': '2. اقرأ إطارات المرسل',
  'transfer.scanKey': 'امسح الرمز الظاهر على الهاتف المستلم.',
  'transfer.showFrames':
      'وجّه الشاشة نحو الهاتف المستلم حتى يقرأ جميع الإطارات.',
  'transfer.frame': 'الإطار {i}/{n}',
  'transfer.tooBig':
      'قد يستغرق هذا النقل وقتًا طويلًا ({n} إطارًا). طريقة الملف أسرع.',
  'transfer.progress': 'تمت قراءة {done}/{total} إطارًا',
  'transfer.done': 'تم',
  'transfer.password': 'كلمة مرور الملف',
  'transfer.passwordRepeat': 'أعد إدخال كلمة المرور',
  'transfer.passwordRule':
      'يجب أن تتكون كلمة المرور من 10 أحرف على الأقل، دون تسلسلات بسيطة مثل aaaaaaaaaa أو 1234567890.',
  'transfer.passwordMismatch': 'كلمتا المرور غير متطابقتين.',
  'transfer.passwordWarning':
      'لا ترسل كلمة المرور بنفس طريقة إرسال الملف؛ قلها وجهًا لوجه أو عبر الهاتف.',
  'transfer.createFile': 'أنشئ الملف وشاركه',
  'transfer.pickFile': 'اختر ملفًا',
  'transfer.open': 'فتح',
  'transfer.working': 'جارٍ التحضير…',
  'transfer.sender': 'المرسل: {name}',
  'transfer.newRecords': '{count} سجل جديد',
  'transfer.confirm': 'استيراد',
  'transfer.imported': 'تم استلام {count} سجل.',
  'transfer.rejected': 'لم يُستلم {count} سجل لأنها لا تطابق القواعد.',
  'transfer.wrongPassword': 'كلمة المرور خاطئة أو الملف تالف.',
  'transfer.wrongCode': 'هذا الرمز ليس رمز استلام Lumen.',
  'transfer.notLumen': 'الملف المحدد ليس ملف .lumen.',
  'transfer.untrusted': 'المرسل غير معروف لدى خادم هذه المدرسة.',
  'transfer.expired':
      'انتهت صلاحية إذن المرسل؛ يجب على المرسل المزامنة مع الخادم أولًا.',
  'transfer.notTeacher': 'المرسل ليس معلم هذا الصف.',
  'transfer.noCommonClass': 'لا يوجد صف مشترك مع هذا الهاتف.',
  'transfer.invalid': 'تعذرت قراءة البيانات. حاول مرة أخرى.',
  'risk.overall': 'الحالة العامة',
  'risk.value.noData': 'لا بيانات',
  'risk.value.absence': '{days} يوم',
  'risk.value.exam': 'المتوسط {avg}',
  'risk.value.meeting': '{count} لقاء',
  'common.delete': 'حذف',
  'common.saved': 'تم الحفظ. سيُرسَل إلى الخادم في المزامنة القادمة.',
  'common.empty': 'لا توجد سجلات.',
  'teacher.classes': 'صفوفي',
  'teacher.studentCount': '{count} طالب',
  'teacher.classRisk': '{red} أحمر · {yellow} أصفر',
  'teacher.noStudents': 'لا يوجد طلاب في هذا الصف بعد.',
  'teacher.pending': '{count} سجل بانتظار المزامنة',
  'teacher.attendance': 'الحضور',
  'teacher.exams': 'الاختبارات',
  'attendance.date': 'التاريخ: {date}',
  'attendance.present': 'حاضر',
  'attendance.absent': 'غائب',
  'attendance.unmarked': 'لم يُسجَّل',
  'attendance.marked': 'سُجِّل {done} من {total}',
  'attendance.allPresent': 'الجميع حاضر',
  'attendance.copyLastWeek': 'نسخ من الأسبوع الماضي',
  'attendance.lastWeekEmpty': 'لا توجد سجلات لهذا اليوم في الأسبوع الماضي.',
  'attendance.nothingToSave': 'لا توجد تغييرات للحفظ.',
  'exam.new': 'اختبار جديد',
  'exam.title': 'اسم الاختبار',
  'exam.maxScore': 'الدرجة القصوى',
  'exam.none': 'لم يُدخَل أي اختبار بعد.',
  'exam.untitled': 'اختبار ({date})',
  'exam.entries': '{count} درجة · القصوى {max}',
  'exam.scoreInvalid': 'يجب أن تكون الدرجة بين 0 و{max}.',
  'exam.titleRequired': 'اكتب اسم الاختبار.',
  'exam.maxInvalid': 'يجب أن تكون الدرجة القصوى أكبر من 0.',
  'profile.attendance': 'آخر سجلات الحضور',
  'profile.exams': 'درجات الاختبارات',
  'profile.meetings': 'لقاءات وليّ الأمر',
  'meeting.add': 'إضافة لقاء',
  'meeting.guardian': 'وليّ الأمر',
  'meeting.noGuardian': 'لم يُحدَّد وليّ الأمر',
  'meeting.note': 'ملاحظة قصيرة (اختياري)',
  'meeting.noteHint': 'لا تكتب معلومات حساسة مثل الصحة أو الوضع العائلي.',
  'meeting.deleteConfirm': 'هل تريد حذف هذا اللقاء؟',
  'roster.rejected': 'لم يقبل الخادم هذا التغيير. تحقّق من البيانات.',
  'teacher.students': 'الطلاب وأولياء الأمور',
  'teacher.content': 'المحتوى',
  'members.needsHub':
      'تتطلب إضافة الطلاب أو أولياء الأمور وإزالتهم الاتصالَ بالخادم.',
  'members.addStudent': 'إضافة طالب',
  'members.addGuardian': 'إضافة وليّ أمر',
  'members.name': 'الاسم الكامل',
  'members.nameRequired': 'اكتب الاسم.',
  'members.linked': 'الطالب أو الطلاب المرتبطون',
  'members.linkedRequired': 'اختر طالبًا واحدًا على الأقل.',
  'members.language': 'لغة وليّ الأمر',
  'members.contact': 'طريقة التواصل',
  'members.contactApp': 'تطبيق وليّ الأمر',
  'members.contactSms': 'الإبلاغ عبر الرسائل القصيرة',
  'members.remove': 'إزالة من الصف',
  'members.removeConfirm':
      'هل تريد إزالة {name} من الصف؟ ستُحذف بيانات الصف من أجهزته أيضًا.',
  'members.guardianOf': 'وليّ أمر: {names}',
  'members.noStudentsYet': 'أضف طالبًا أولًا قبل إضافة وليّ أمر.',
  'invite.title': 'رمز الدعوة',
  'invite.instructions': 'يفتح {name} التطبيق ويختار دوره ويُدخل هذا الرمز.',
  'invite.expires': 'صالح حتى: {date}',
  'invite.once': 'يُعرض الرمز الآن فقط؛ دوّنه.',
  'invite.smsNone':
      'يُبلَّغ وليّ الأمر هذا عبر الرسائل القصيرة؛ لا يُنشأ رمز للتطبيق.',
  'invite.done': 'تم',
  'consent.label': 'موافقة وليّ الأمر على الرسائل القصيرة والإبلاغ',
  'consent.for': 'بشأن {student}',
  'content.assignments': 'الواجبات',
  'content.notes': 'ملاحظات الدروس',
  'content.addAssignment': 'إضافة واجب',
  'content.addNote': 'إضافة ملاحظة درس',
  'content.title': 'العنوان',
  'content.titleRequired': 'اكتب العنوان.',
  'content.body': 'النص',
  'content.due': 'التسليم: {date}',
  'content.youtube': 'رابط YouTube (اختياري)',
  'content.youtubeInvalid': 'يُقبل رابط YouTube فقط.',
  'content.open': 'فتح',
  'content.openFailed': 'تعذّر فتح الرابط؛ تحقّق من الاتصال بالإنترنت.',
  'content.deleteConfirm': 'هل تريد حذف هذا السجل؟',
  'consent.given': 'توجد موافقة',
  'consent.none': 'لا توجد موافقة',
  'profile.guardians': 'أولياء الأمور والموافقة',
  'explain.absence.summary':
      'هذا الفصل {days} يوم غياب؛ المتبقي من الحد {left} يوم.',
  'explain.absence.rising': 'هناك زيادة في آخر أسبوعين.',
  'explain.absence.falling': 'هناك انخفاض في آخر أسبوعين.',
  'explain.absence.steady': 'آخر أسبوعين مثل الأسبوعين السابقين.',
  'explain.exam.none': 'لا توجد نتائج امتحانات هذا الفصل.',
  'explain.exam.average': 'متوسط {count} امتحانات هذا الفصل {avg}%.',
  'explain.exam.drop': 'انخفاض {points} نقطة في آخر امتحان مقارنة بالسابق.',
  'explain.exam.rise': 'ارتفاع {points} نقطة في آخر امتحان مقارنة بالسابق.',
  'explain.exam.stable': 'آخر امتحان قريب من السابق.',
  'source.label': 'المصدر: {source}',
  'member.dataAsOf': 'المعلومات محدّثة حتى: {date}',
  'member.neverSynced': 'لم تتم المزامنة بعد؛ قد تكون المعلومات ناقصة.',
  'member.noAssignments': 'لا توجد واجبات.',
  'member.noNotes': 'لا توجد ملاحظات دروس.',
  'member.noStudents': 'لم يتم العثور على طالب مرتبط. جرّب المزامنة.',
  'student.absenceTitle': 'الغياب',
  'student.absenceDays': 'غبت {days} يوم',
  'student.allowanceLeft': 'المتبقي لك: {days} يوم',
  'guardian.child': 'الطالب',
  'guardian.absenceAnalysis': 'تحليل الغياب',
  'guardian.termAbsence': 'هذا الفصل: {days} يوم · المتبقي: {left} يوم',
  'guardian.twoWeeks':
      'آخر أسبوعين: {last} يوم · الأسبوعان السابقان: {prev} يوم',
  'guardian.absenceDates': 'أيام الغياب: {dates}',
  'guardian.exams': 'نتائج الامتحانات',
  'guardian.examScore': '{score} / {max} · {percent}%',
  'guardian.noExams': 'لا توجد نتائج امتحانات.',
  'simpleRisk.title': 'حالتك',
  'teacher.sms': 'رسائل لأولياء الأمور',
  'smsScreen.needsHub':
      'قائمة الرسائل وأرقام أولياء الأمور موجودة في المحور. تفتح عند الاتصال به.',
  'smsScreen.reload': 'تحديث',
  'smsScreen.pickTitle': 'الطلاب الذين ستُعدّ لهم رسالة',
  'smsScreen.pickHint':
      'يتم تحديد الطلاب ذوي الضوء الأصفر والأحمر مسبقًا. تُعدّ الرسالة من قالب المخاطر ولا تُرسل قبل موافقتك.',
  'smsScreen.prepare': 'إعداد',
  'smsScreen.created': 'تم إعداد {count} مسودة؛ بانتظار موافقتك.',
  'smsScreen.skippedTitle': 'لم يتم إعدادها',
  'smsScreen.to': '{student} · ولي الأمر: {guardian}',
  'smsScreen.length': '{units} · {segments}',
  'smsScreen.approveTitle': 'هل تُرسل هذه الرسالة إلى ولي الأمر؟',
  'smsScreen.phones': 'أرقام أولياء الأمور (عبر الرسائل)',
  'smsScreen.phoneNone': 'لا يوجد رقم',
  'smsScreen.phoneEdit': 'إدخال الرقم',
  'smsScreen.phoneDelete': 'حذف الرقم',
  'smsScreen.phoneHint':
      'يُحفظ الرقم في المحور فقط؛ لا يُخزَّن على هذا الهاتف ويظهر مخفيًا فقط.',
  'smsScreen.phoneDeleted': 'تم حذف الرقم.',
  'smsScreen.statusChanged': 'الحالة: {status}',
  'teacher.ai': 'اقتراح الذكاء الاصطناعي',
  'aiScreen.title': 'اقتراح الذكاء الاصطناعي: {name}',
  'aiScreen.needsHub':
      'تُعدّ الاقتراحات على الخادم المحلي. يمكن استخدامها عند الاتصال به؛ الملاحظات المشتركة أدناه.',
  'aiScreen.task': 'المهمة',
  'aiScreen.language': 'لغة الملاحظة',
  'aiScreen.generate': 'إعداد اقتراح',
  'aiScreen.teacherOnly':
      'هذه القائمة تظهر لك فقط ولا تُرسل إلى الطالب أو وليّ الأمر.',
  'aiScreen.teacherSummary': 'ملخص لك فقط',
  'aiScreen.suggestions': 'اقتراحات',
  'aiScreen.patterns': 'أنماط ملحوظة',
  'aiScreen.reasons': 'أسباب محتملة يمكن السؤال عنها أثناء الحديث',
  'aiScreen.edit': 'النص الذي سيُشارك (يمكنك تعديله)',
  'aiScreen.audience': 'من يرى الملاحظة؟',
  'aiScreen.audienceGuardian': 'وليّ الأمر فقط',
  'aiScreen.audienceBoth': 'الطالب ووليّ الأمر',
  'aiScreen.share': 'الموافقة والمشاركة',
  'aiScreen.confirmTitle': 'هل تريد مشاركة هذه الملاحظة؟',
  'aiScreen.confirmNote':
      'سيُرسل النص الذي توافق عليه في المزامنة التالية إلى: {audience}.',
  'aiScreen.shared': 'حُفظت الملاحظة وستُرسل في المزامنة التالية.',
  'aiScreen.forbidden':
      'يحتوي النص على تعبير يتعلق بالصحة أو الوضع العائلي ("{term}"). لا تُشارك هذه المعلومات؛ يرجى تعديل النص.',
  'aiScreen.empty': 'لا يمكن أن يكون النص فارغًا.',
  'aiScreen.sharedNotes': 'الملاحظات المشتركة',
  'aiScreen.noNotes': 'لا توجد ملاحظات مشتركة بعد.',
  'aiScreen.undo': 'تراجع',
  'aiScreen.undoConfirm':
      'هل تريد سحب هذه الملاحظة؟ ستُحذف أيضًا من جهاز الطالب ووليّ الأمر في المزامنة التالية.',
  'aiNote.title': 'ملاحظات من معلمك',
  'aiNote.approved': 'وافق عليها المعلم · {date}',
  'home.syncRecovered':
      'فُتح الخادم المحلي من نسخة احتياطية. عدد السجلات المعادة من هذا الهاتف: {count}.',
  'home.syncRecoveryTitle': 'سجلات لم تُنقل إلى الخادم الاحتياطي',
  'home.syncRecoveryNote':
      'هذه السجلات باقية في الهاتف ولم تُحذف. أبلغ إدارة المدرسة.',
  'home.syncRecoveryMissing':
      'تعذر نقل سجلات هذه الصفوف إلى الخادم الاحتياطي: {classes}. السجلات محفوظة على هذا الهاتف؛ أبلغ إدارة المدرسة.',
  'common.close': 'إغلاق',
  'sms.length.parts.one': '{n} جزء',
  'sms.length.parts.two': '{n} جزأين',
  'sms.length.parts.few': '{n} أجزاء',
  'sms.length.parts.many': '{n} جزءًا',
  'sms.length.parts.other': '{n} جزء',
  'sms.length.chars.one': '{n} حرف',
  'sms.length.chars.two': '{n} حرفين',
  'sms.length.chars.few': '{n} أحرف',
  'sms.length.chars.many': '{n} حرفًا',
  'sms.length.chars.other': '{n} حرف',
};

const Map<String, String> _coreEn = {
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
  'sms.lengthWarning': 'Message will be sent in {segments} ({units}).',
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
      'Create teacher accounts and assign them to classes. Teachers sign in on their own phone with this username, password and PIN. You only see the students\' risk lights.',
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
  'admin.risk.title': 'Risk status of classes',
  'admin.risk.students': 'Students: {count}',
  'admin.risk.period': 'Term {start} – {end} · as of {asOf}',
  'admin.risk.note':
      'Lights are calculated on this phone from absences, exam average and number of meetings. Raw records and guardian details are not shown; this screen is not saved on the phone.',
  'admin.risk.empty': 'There are no students in this class.',
  'admin.risk.retry': 'Try again',
  'admin.risk.unavailable':
      'This hub does not support the risk view yet. It will appear here once the hub is updated.',
  'common.save': 'Save',
  'transfer.title': 'Sync without hub',
  'transfer.hint':
      'When there is no hub, share records with another teacher\'s phone by QR or file. Records reach the hub on the next connection.',
  'transfer.qrReceive': 'Receive by QR',
  'transfer.qrReceiveHint': 'This phone receives records.',
  'transfer.qrSend': 'Send by QR',
  'transfer.qrSendHint': 'This phone shows its records to the other phone.',
  'transfer.fileExport': 'Export to file',
  'transfer.fileExportHint':
      'Password-protected .lumen file: carry it by USB, Bluetooth or message.',
  'transfer.fileImport': 'Import from file',
  'transfer.fileImportHint': 'Opens a .lumen file.',
  'transfer.needsHubSync': 'To send, sync this phone with the hub once first.',
  'transfer.showKey': '1. Let the sending phone scan this code.',
  'transfer.scanFrames': '2. Scan the sender\'s frames',
  'transfer.scanKey': 'Scan the code on the receiving phone.',
  'transfer.showFrames':
      'Hold the screen towards the receiving phone until it has read every frame.',
  'transfer.frame': 'Frame {i}/{n}',
  'transfer.tooBig':
      'This transfer may take a while ({n} frames). The file option is faster.',
  'transfer.progress': '{done}/{total} frames read',
  'transfer.done': 'Done',
  'transfer.password': 'File password',
  'transfer.passwordRepeat': 'Repeat the password',
  'transfer.passwordRule':
      'Password must be at least 10 characters, with no simple sequences like aaaaaaaaaa or 1234567890.',
  'transfer.passwordMismatch': 'Passwords do not match.',
  'transfer.passwordWarning':
      'Do not send the password the same way as the file; tell it in person or by phone.',
  'transfer.createFile': 'Create and share file',
  'transfer.pickFile': 'Choose file',
  'transfer.open': 'Open',
  'transfer.working': 'Preparing…',
  'transfer.sender': 'Sender: {name}',
  'transfer.newRecords': '{count} new records',
  'transfer.confirm': 'Import',
  'transfer.imported': '{count} records received.',
  'transfer.rejected':
      '{count} records did not follow the rules and were not received.',
  'transfer.wrongPassword': 'Wrong password or damaged file.',
  'transfer.wrongCode': 'This is not a Lumen receiver code.',
  'transfer.notLumen': 'The selected file is not a .lumen file.',
  'transfer.untrusted': 'The sender is not recognised by this school\'s hub.',
  'transfer.expired':
      'The sender\'s permission has expired; the sender must sync with the hub first.',
  'transfer.notTeacher': 'The sender is not a teacher of this class.',
  'transfer.noCommonClass': 'No class in common with this phone.',
  'transfer.invalid': 'Could not read the data. Please try again.',
  'risk.overall': 'Overall',
  'risk.value.noData': 'NO DATA',
  'risk.value.absence': '{days} days',
  'risk.value.exam': 'avg. {avg}',
  'risk.value.meeting': '{count} meetings',
  'common.delete': 'Delete',
  'common.saved': 'Saved. It goes to the hub at the next sync.',
  'common.empty': 'No records.',
  'teacher.classes': 'My classes',
  'teacher.studentCount': '{count} students',
  'teacher.classRisk': '{red} red · {yellow} yellow',
  'teacher.noStudents': 'No students in this class yet.',
  'teacher.pending': '{count} records waiting to sync',
  'teacher.attendance': 'Attendance',
  'teacher.exams': 'Exams',
  'attendance.date': 'Date: {date}',
  'attendance.present': 'Present',
  'attendance.absent': 'Absent',
  'attendance.unmarked': 'Not marked',
  'attendance.marked': '{done}/{total} marked',
  'attendance.allPresent': 'Mark all present',
  'attendance.copyLastWeek': 'Copy from last week',
  'attendance.lastWeekEmpty': 'No records for this day last week.',
  'attendance.nothingToSave': 'No changes to save.',
  'exam.new': 'New exam',
  'exam.title': 'Exam name',
  'exam.maxScore': 'Maximum score',
  'exam.none': 'No exams entered yet.',
  'exam.untitled': 'Exam ({date})',
  'exam.entries': '{count} scores · max {max}',
  'exam.scoreInvalid': 'Score must be between 0 and {max}.',
  'exam.titleRequired': 'Enter the exam name.',
  'exam.maxInvalid': 'Maximum score must be greater than 0.',
  'profile.attendance': 'Recent attendance',
  'profile.exams': 'Exam scores',
  'profile.meetings': 'Guardian meetings',
  'meeting.add': 'Add meeting',
  'meeting.guardian': 'Guardian',
  'meeting.noGuardian': 'No guardian selected',
  'meeting.note': 'Short note (optional)',
  'meeting.noteHint':
      'Do not write sensitive details such as health or family situation.',
  'meeting.deleteConfirm': 'Delete this meeting?',
  'roster.rejected': 'The hub did not accept this change. Check the details.',
  'teacher.students': 'Students and guardians',
  'teacher.content': 'Content',
  'members.needsHub':
      'Adding or removing students and guardians needs a connection to the hub.',
  'members.addStudent': 'Add student',
  'members.addGuardian': 'Add guardian',
  'members.name': 'Full name',
  'members.nameRequired': 'Enter the name.',
  'members.linked': 'Linked student(s)',
  'members.linkedRequired': 'Select at least one student.',
  'members.language': 'Guardian\'s language',
  'members.contact': 'Contact preference',
  'members.contactApp': 'Guardian app',
  'members.contactSms': 'Inform by SMS',
  'members.remove': 'Remove from class',
  'members.removeConfirm':
      'Remove {name} from the class? Class data on their devices is deleted too.',
  'members.guardianOf': 'Guardian of: {names}',
  'members.noStudentsYet': 'Add a student before adding a guardian.',
  'invite.title': 'Invite code',
  'invite.instructions':
      '{name} opens the app, picks their role and enters this code.',
  'invite.expires': 'Valid until: {date}',
  'invite.once': 'The code is shown only now; write it down.',
  'invite.smsNone': 'This guardian is informed by SMS; no app code is created.',
  'invite.done': 'Done',
  'consent.label': 'Guardian consent for SMS and notifications',
  'consent.for': 'For {student}',
  'content.assignments': 'Assignments',
  'content.notes': 'Lesson notes',
  'content.addAssignment': 'Add assignment',
  'content.addNote': 'Add lesson note',
  'content.title': 'Title',
  'content.titleRequired': 'Enter a title.',
  'content.body': 'Text',
  'content.due': 'Due: {date}',
  'content.youtube': 'YouTube link (optional)',
  'content.youtubeInvalid': 'Only YouTube links are accepted.',
  'content.open': 'Open',
  'content.openFailed':
      'Could not open the link; check the internet connection.',
  'content.deleteConfirm': 'Delete this item?',
  'consent.given': 'Consent given',
  'consent.none': 'No consent',
  'profile.guardians': 'Guardians and consent',
  'explain.absence.summary':
      'This term: {days} days absent; {left} days of allowance left.',
  'explain.absence.rising': 'Absences rose in the last two weeks.',
  'explain.absence.falling': 'Absences fell in the last two weeks.',
  'explain.absence.steady': 'The last two weeks match the two before.',
  'explain.exam.none': 'No exam results this term.',
  'explain.exam.average': 'Average of {count} exams this term: {avg}%.',
  'explain.exam.drop':
      'The latest exam is {points} points lower than the one before.',
  'explain.exam.rise':
      'The latest exam is {points} points higher than the one before.',
  'explain.exam.stable': 'The latest exam is close to the one before.',
  'source.label': 'Source: {source}',
  'member.dataAsOf': 'Information is up to date as of {date}',
  'member.neverSynced': 'Not synced yet; information may be incomplete.',
  'member.noAssignments': 'No assignments.',
  'member.noNotes': 'No lesson notes.',
  'member.noStudents': 'No linked student found. Try syncing.',
  'student.absenceTitle': 'Absence',
  'student.absenceDays': 'You missed {days} days',
  'student.allowanceLeft': 'Allowance left: {days} days',
  'guardian.child': 'Student',
  'guardian.absenceAnalysis': 'Absence analysis',
  'guardian.termAbsence': 'This term: {days} days · Left: {left} days',
  'guardian.twoWeeks':
      'Last two weeks: {last} days · Two weeks before: {prev} days',
  'guardian.absenceDates': 'Days absent: {dates}',
  'guardian.exams': 'Exam results',
  'guardian.examScore': '{score} / {max} · {percent}%',
  'guardian.noExams': 'No exam results.',
  'simpleRisk.title': 'Your status',
  'teacher.sms': 'SMS to guardians',
  'smsScreen.needsHub':
      'The SMS queue and guardian numbers live on the hub. They open when you are connected.',
  'smsScreen.reload': 'Refresh',
  'smsScreen.pickTitle': 'Students to prepare SMS for',
  'smsScreen.pickHint':
      'Students with a yellow or red light are preselected. The message comes from the risk template and is not sent until you approve it.',
  'smsScreen.prepare': 'Prepare',
  'smsScreen.created': '{count} drafts prepared; waiting for your approval.',
  'smsScreen.skippedTitle': 'Not prepared',
  'smsScreen.to': '{student} · guardian: {guardian}',
  'smsScreen.length': '{units} · {segments}',
  'smsScreen.approveTitle': 'Send this message to the guardian?',
  'smsScreen.phones': 'Guardian numbers (SMS contact)',
  'smsScreen.phoneNone': 'No number',
  'smsScreen.phoneEdit': 'Enter number',
  'smsScreen.phoneDelete': 'Delete number',
  'smsScreen.phoneHint':
      'The number is stored only on the hub; it is not kept on this phone and is shown only masked.',
  'smsScreen.phoneDeleted': 'Number deleted.',
  'smsScreen.statusChanged': 'Status: {status}',
  'teacher.ai': 'AI suggestion',
  'aiScreen.title': 'AI suggestion: {name}',
  'aiScreen.needsHub':
      'AI suggestions are prepared on the hub. Connect to the hub to use them; shared notes are below.',
  'aiScreen.task': 'Task',
  'aiScreen.language': 'Note language',
  'aiScreen.generate': 'Prepare suggestion',
  'aiScreen.teacherOnly':
      'This list is shown only to you; it is never sent to the student or guardian.',
  'aiScreen.teacherSummary': 'Summary for you only',
  'aiScreen.suggestions': 'Suggestions',
  'aiScreen.patterns': 'Observed patterns',
  'aiScreen.reasons': 'Possible reasons to ask about',
  'aiScreen.edit': 'Text to share (you can edit it)',
  'aiScreen.audience': 'Who should see it?',
  'aiScreen.audienceGuardian': 'Guardian only',
  'aiScreen.audienceBoth': 'Student and guardian',
  'aiScreen.share': 'Approve and share',
  'aiScreen.confirmTitle': 'Share this note?',
  'aiScreen.confirmNote':
      'The text you approve goes to {audience} at the next sync.',
  'aiScreen.shared': 'Note saved; it will be sent at the next sync.',
  'aiScreen.forbidden':
      'The text mentions health or family circumstances ("{term}"). Such information is not shared; please change the text.',
  'aiScreen.empty': 'The text to share cannot be empty.',
  'aiScreen.sharedNotes': 'Shared notes',
  'aiScreen.noNotes': 'No notes shared yet.',
  'aiScreen.undo': 'Withdraw',
  'aiScreen.undoConfirm':
      'Withdraw this note? It is also removed from the student and guardian devices at the next sync.',
  'aiNote.title': 'Notes from your teacher',
  'aiNote.approved': 'Approved by the teacher · {date}',
  'home.syncRecovered':
      'The hub was restored from a backup; {count} records from this phone were sent back to it.',
  'home.syncRecoveryTitle': 'Records the backup hub did not accept',
  'home.syncRecoveryNote':
      'These records are still on this phone; nothing was deleted. Please tell the school administrator.',
  'home.syncRecoveryMissing':
      'Records of these classes could not be moved to the backup hub: {classes}. They are kept on this phone; please tell the school administrator.',
  'common.close': 'Close',
  'sms.length.parts.one': '{n} SMS part',
  'sms.length.parts.two': '{n} SMS parts',
  'sms.length.parts.few': '{n} SMS parts',
  'sms.length.parts.many': '{n} SMS parts',
  'sms.length.parts.other': '{n} SMS parts',
  'sms.length.chars.one': '{n} character',
  'sms.length.chars.two': '{n} characters',
  'sms.length.chars.few': '{n} characters',
  'sms.length.chars.many': '{n} characters',
  'sms.length.chars.other': '{n} characters',
};
