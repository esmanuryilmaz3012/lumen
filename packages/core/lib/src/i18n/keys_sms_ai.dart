/// SMS kuyruğu, gateway ve yapay zeka metinleri (Adım 8–9).
///
/// Sahibi: Ş bilgisayarı (bkz. CODEOWNERS). Bu alandaki yeni metinler
/// yalnızca bu dosyaya, üç dilde birden eklenir; `i18n_test.dart` denetler.
/// Adım 1–5'ten kalan `sms.` ve `ai.` anahtarları `keys.dart`'ta kalır; aynı
/// anahtar burada yeniden tanımlanırsa derleme hata verir.
library;

abstract final class SmsAiKeys {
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

const Map<String, String> smsAiTr = {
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
  'ai.exam.average': 'Dönem ortalaması %{avg} ({count} sınav).',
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
      'Dönemde {days} gün devamsızlık; son iki haftada {last}, önceki iki haftada {prev} gün.',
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
      'Sayın veli, {name} için dönem bilgisi: devamsızlık {days} gün, {exam}. Genel durum: {light} ({level}). Öğrencimizin gelişimini birlikte desteklemek için sizinle görüşmek isteriz. Saygılarımızla, sınıf öğretmeni.',
};

const Map<String, String> smsAiAr = {
  'ai.teacher_check': 'هذا اقتراح فقط؛ يجب أن يتحقق منه المعلم.',
  'ai.translated': 'مترجم',
  'ai.not_translated': 'غير مترجم',
  'ai.lesson.not_simplified': 'تعذّر إعداد شرح مبسّط؛ يُعرض النص الأصلي.',
  'ai.lesson.simplified': 'شرح مبسّط لولي الأمر',
  'ai.task.examAnalysis': 'تحليل الامتحانات',
  'ai.task.absenceChecklist': 'قائمة مراجعة الغياب',
  'ai.task.guardianDraft': 'مسودة رسالة لولي الأمر',
  'ai.task.lessonExplain': 'شرح مبسّط لملاحظة الدرس',
  'ai.task.translate': 'ترجمة',
  'ai.exam.none': 'لا توجد درجات امتحانات لهذا الفصل.',
  'ai.exam.average': 'معدل الفصل {avg}% ({count} امتحانات).',
  'ai.exam.best': 'الأعلى: {exam}.',
  'ai.exam.worst': 'الأدنى: {exam}.',
  'ai.exam.trend.up': 'هناك تحسّن في الامتحان الأخير.',
  'ai.exam.trend.down': 'هناك تراجع في الامتحان الأخير.',
  'ai.exam.trend.flat': 'النتائج مستقرة.',
  'ai.exam.trend.insufficient': 'يلزم امتحانان على الأقل لمعرفة الاتجاه.',
  'ai.exam.guardian.up':
      'معدل طفلكم في الامتحانات {avg}%؛ هناك تقدم جيد في الامتحان الأخير.',
  'ai.exam.guardian.down':
      'معدل طفلكم في الامتحانات {avg}%؛ هناك تراجع بسيط في الامتحان الأخير ويمكننا دعمه معًا.',
  'ai.exam.guardian.flat': 'معدل طفلكم في الامتحانات {avg}%؛ النتائج مستقرة.',
  'ai.exam.guardian.insufficient': 'معدل طفلكم في الامتحانات {avg}%.',
  'ai.exam.suggest.review_weak_topics':
      'راجعوا موضوعات الامتحان الأضعف بمراجعة قصيرة.',
  'ai.exam.suggest.extra_practice': 'قدّموا تمارين إضافية.',
  'ai.exam.suggest.check_understanding':
      'تحققوا في الصف من فهم المفاهيم الأساسية.',
  'ai.exam.suggest.peer_study': 'اقترحوا الدراسة مع زميل.',
  'ai.exam.suggest.meet_guardian': 'خطّطوا للقاء قصير مع ولي الأمر.',
  'ai.exam.suggest.praise_progress': 'أثنوا على التقدم.',
  'ai.absence.none': 'لا يوجد غياب في هذا الفصل.',
  'ai.absence.summary':
      'غياب {days} يومًا في الفصل؛ {last} في الأسبوعين الأخيرين و{prev} في الأسبوعين السابقين.',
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
      'ولي الأمر الكريم، معلومات الفصل عن {name}: الغياب {days} يومًا، {exam}. الحالة العامة: {light} ({level}). نرغب في التحدث معكم لدعم تقدّم الطالب معًا. مع التحية، معلم الصف.',
};

const Map<String, String> smsAiEn = {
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
  'ai.exam.average': 'Term average {avg}% ({count} exams).',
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
      '{days} days absent this term; {last} in the last two weeks, {prev} in the two weeks before.',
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
      'Dear parent, term information for {name}: {days} days absent, {exam}. Overall status: {light} ({level}). We would like to talk with you to support the student\'s progress together. Kind regards, class teacher.',
};
