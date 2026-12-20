/// Hub yapay zeka servisi (§4, ADR-005, ADR-043).
///
/// Sıra her zaman aynıdır: önce Katman 1 şablonu üretilir; Katman 2a modeli
/// açık ve hazırsa kimliksizleştirilmiş istem gönderilir, çıktı şemaya ve yasak
/// içerik denetimine uyarsa `hubModel` etiketiyle döner. Aksi hâlde şablon
/// döner. Çıktı hub'da saklanmaz ve günlüğe yazılmaz; öğretmen onaylamadan
/// öğrenciye veya veliye gitmez.
library;

import 'package:lumen_core/lumen_core.dart';

import '../hub_service.dart';
import 'local_model.dart';

class AiService {
  AiService(this._hub, {this.model, DateTime Function()? clock})
      : _clock = clock ?? (() => DateTime.now().toUtc());

  final HubService _hub;

  /// `null`: Katman 2a kapalı (varsayılan; `serve --ai-model` ile açılır).
  final LocalModel? model;
  final DateTime Function() _clock;

  Future<Map<String, Object?>> status() async => {
        'enabled': model != null,
        'model': model?.name,
        'available': model != null && await model!.available(),
      };

  /// [body]: `{task, locale?, studentId?, title?, text?, targetLocale?}`.
  /// Yetki çağıran tarafından (`requireTeacherOf`) denetlenmiş olmalıdır.
  Future<AiResult> generate(String classId, Map<String, Object?> body) async {
    final task = AiTask.tryParse(body['task']) ??
        (throw HubError.badRequest(
            '"task" şunlardan biri olmalı: ${AiTask.values.map((t) => t.name).join(', ')}'));
    final locale = _locale(body['locale'] ?? defaultLocale.code, 'locale');
    final roster = _hub.roster(classId).roster;
    final pseudonymizer = Pseudonymizer.forRoster(roster.members);
    final asOf = dayOf(_clock());
    final term = termFor(asOf);

    RosterMember student() {
      final id = body['studentId'];
      if (id is! String || id.isEmpty) {
        throw HubError.badRequest('"studentId" gerekli');
      }
      final m = roster.member(id);
      if (m == null || m.role != MemberRole.student) {
        throw HubError.notFound('öğrenci bulunamadı');
      }
      return m;
    }

    final (AiResult template, AiPrompt prompt) = switch (task) {
      AiTask.examAnalysis => () {
          final s = student();
          final f = ExamFacts.fromLog(_hub.classLog(classId), s.id,
              term: term, asOf: asOf);
          return (
            examAnalysisTemplate(f, locale: locale),
            examAnalysisPrompt(f,
                studentCode: pseudonymizer.codeFor(s.displayName)!,
                locale: locale,
                pseudonymizer: pseudonymizer),
          );
        }(),
      AiTask.absenceChecklist => () {
          final s = student();
          final f = AbsenceFacts.fromLog(_hub.classLog(classId), s.id,
              term: term, asOf: asOf);
          return (
            absenceChecklistTemplate(f, locale: locale),
            absenceChecklistPrompt(f,
                studentCode: pseudonymizer.codeFor(s.displayName)!,
                locale: locale),
          );
        }(),
      AiTask.guardianDraft => () {
          final s = student();
          final f = GuardianFacts.fromLog(_hub.classLog(classId), s.id,
              term: term, asOf: asOf);
          return (
            guardianDraftTemplate(f,
                studentName: s.displayName, locale: locale),
            guardianDraftPrompt(f,
                studentCode: pseudonymizer.codeFor(s.displayName)!,
                locale: locale),
          );
        }(),
      AiTask.lessonExplain => () {
          final title = _text(body, 'title', max: 200, required: false);
          final text = _text(body, 'text', max: aiMaxTextInput);
          return (
            lessonExplainTemplate(title: title, text: text, locale: locale),
            lessonExplainPrompt(
                title: title,
                text: text,
                locale: locale,
                pseudonymizer: pseudonymizer),
          );
        }(),
      AiTask.translate => () {
          final text = _text(body, 'text', max: aiMaxTextInput);
          final target = _locale(body['targetLocale'], 'targetLocale');
          return (
            translateTemplate(text: text, targetLocale: target),
            translatePrompt(
                text: text, targetLocale: target, pseudonymizer: pseudonymizer),
          );
        }(),
    };

    final m = model;
    if (m == null) return template;
    final raw = await m.chat(
        system: prompt.system, user: prompt.user, schema: prompt.schema);
    if (raw == null) return template;
    return acceptModelOutput(
          template: template,
          prompt: prompt,
          rawOutput: raw,
          pseudonymizer: pseudonymizer,
        ) ??
        template;
  }

  static String _locale(Object? value, String field) {
    if (value is String && supportedLocales.any((l) => l.code == value)) {
      return value;
    }
    throw HubError.badRequest(
        '"$field" şunlardan biri olmalı: ${supportedLocales.map((l) => l.code).join(', ')}');
  }

  static String _text(
    Map<String, Object?> body,
    String field, {
    required int max,
    bool required = true,
  }) {
    final v = body[field];
    if (v == null && !required) return '';
    if (v is! String || (required && v.trim().isEmpty)) {
      throw HubError.badRequest('"$field" gerekli');
    }
    if (v.length > max) {
      throw HubError.badRequest('"$field" en fazla $max karakter olabilir');
    }
    return v;
  }
}
