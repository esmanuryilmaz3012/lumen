import 'package:meta/meta.dart';

import '../i18n/keys.dart';

/// Yapay zeka görevleri (§4). Değerler API'de kullanılır; değiştirilmez.
enum AiTask {
  /// Sınav analizi: eğilim, en güçlü/zayıf sınav, öneri, veliye sade açıklama.
  examAnalysis,

  /// Devamsızlık nedeni kontrol listesi: yalnızca öneri, sağlık/aile yok.
  absenceChecklist,

  /// Veli bilgilendirme taslağı.
  guardianDraft,

  /// Ders notunun veli için sade dille açıklaması.
  lessonExplain,

  /// Çeviri.
  translate;

  static AiTask? tryParse(Object? value) {
    for (final t in values) {
      if (t.name == value) return t;
    }
    return null;
  }
}

/// Çıktının kaynağı; her çıktıda görünür (§4, ADR-005).
enum AiSource {
  template,
  hubModel,
  deviceModel,
  cloud;

  /// Kaynak etiketinin i18n anahtarı (`ai.source.*`).
  String get labelKey => switch (this) {
        AiSource.template => I18nKeys.aiSourceTemplate,
        AiSource.hubModel => I18nKeys.aiSourceHubModel,
        AiSource.deviceModel => I18nKeys.aiSourceDeviceModel,
        AiSource.cloud => I18nKeys.aiSourceCloud,
      };
}

/// Bir yapay zeka görevinin çıktısı.
///
/// [data] göreve özgüdür (bkz. `ai_templates.dart`): hem kodlar hem de
/// [locale] dilinde hazır metinler içerir; istemci ayrıca çeviri yapmaz.
/// Çıktı öğretmen onayı olmadan öğrenciye veya veliye gösterilmez.
@immutable
class AiResult {
  const AiResult({
    required this.task,
    required this.source,
    required this.locale,
    required this.data,
  });

  factory AiResult.fromJson(Map<String, Object?> json) => AiResult(
        task: AiTask.tryParse(json['task']) ??
            (throw FormatException('bilinmeyen görev', json['task'])),
        source: AiSource.values.byName(json['source']! as String),
        locale: json['locale']! as String,
        data: Map<String, Object?>.from(json['data']! as Map),
      );

  final AiTask task;
  final AiSource source;
  final String locale;
  final Map<String, Object?> data;

  AiResult withModel(Map<String, Object?> data) => AiResult(
      task: task, source: AiSource.hubModel, locale: locale, data: data);

  Map<String, Object?> toJson() => {
        'task': task.name,
        'source': source.name,
        'locale': locale,
        'data': data,
      };
}
