/// Lumen ortak çekirdeği.
///
/// Hub (Dart shelf), mobil ve web (Flutter) bu paketi kullanır. Paket
/// Flutter'a bağımlı değildir; böylece aynı olay seti her platformda aynı
/// sonucu üretir (ADR-001).
library;

export 'src/ai/ai.dart';
export 'src/attendance/attendance.dart';
export 'src/content/content.dart';
export 'src/events/event.dart';
export 'src/events/event_log.dart';
export 'src/events/hlc.dart';
export 'src/events/projection.dart';
export 'src/exams/exams.dart';
export 'src/i18n/keys.dart';
export 'src/i18n/keys_sms_ai.dart';
export 'src/i18n/keys_web.dart';
export 'src/i18n/locales.dart';
export 'src/meetings/meetings.dart';
export 'src/member/ai_notes.dart';
export 'src/member/explanations.dart';
export 'src/member/member_view.dart';
export 'src/net/dns_message.dart';
export 'src/risk/risk_config.dart';
export 'src/risk/risk_engine.dart';
export 'src/risk/risk_models.dart';
export 'src/risk/student_risk_status.dart';
export 'src/roster/member_slice.dart';
export 'src/roster/roster.dart';
export 'src/roster/roster_signer.dart';
export 'src/sms/sms.dart';
export 'src/sync/device_cert.dart';
export 'src/sync/event_rules.dart';
export 'src/sync/hub_sync.dart';
export 'src/sync/lumen_file.dart';
export 'src/sync/qr_frames.dart';
export 'src/sync/sealed.dart';
export 'src/sync/transfer.dart';
export 'src/util/canonical_json.dart';
export 'src/util/dates.dart';

/// `packages/core` sürümü. Hub `/health` uç noktasında yayınlar.
const String lumenCoreVersion = '0.1.0';
