/// Öğretmen için yapay zeka önerileri (ADR-043, ADR-020).
///
/// Hub görevi Katman 1 şablonuyla ya da (açıksa) Katman 2a modeliyle üretir ve
/// sonucu saklamadan döner. Öğretmen sonucu görür, düzenler ve isterse onaylar;
/// onaylanan metin `ai_note` olayı olarak yazılır (bkz. `AppController`).
library;

import 'package:lumen_core/lumen_core.dart';

import '../auth/sign_in.dart';
import '../storage/local_store.dart';

class AiAccess {
  AiAccess(this.access);

  final AccessService access;

  /// Öğrenciye özgü bir görevi hub'da çalıştırır. Hub'a ulaşılamazsa
  /// `SignInProblem.unreachable`, oturum bittiyse `tokenExpired` fırlatır.
  Future<AiResult> generate(
    LocalAccount t,
    String classId,
    AiTask task, {
    required String studentId,
    required String locale,
  }) => access.teacherOnline(
    t,
    classId,
    (c, tok) async => AiResult.fromJson(
      await c.generateAi(tok, classId, {
        'task': task.name,
        'studentId': studentId,
        'locale': locale,
      }),
    ),
  );
}
