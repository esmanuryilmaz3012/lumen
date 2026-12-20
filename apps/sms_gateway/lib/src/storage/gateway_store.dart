/// Gateway'in kalıcı durumu: yapılandırma (belirteç) ve gönderim günlüğü.
///
/// Günlük, çift gönderimi önler (ADR-041): bir mesaj id'si bir kez
/// gönderildiyse hub onu yeniden verse bile tekrar gönderilmez, yalnızca
/// sonuç yeniden bildirilir. Günlükte numara ve metin tutulmaz.
library;

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../hub/gateway_client.dart';

/// Bir mesajın gönderim sonucu.
class SendRecord {
  const SendRecord({
    required this.id,
    required this.sent,
    required this.at,
    this.reason,
    this.maskedPhone,
    this.reported = false,
  });

  factory SendRecord.fromJson(Map<String, Object?> j) => SendRecord(
    id: j['id']! as String,
    sent: j['sent']! as bool,
    at: DateTime.parse(j['at']! as String),
    reason: j['reason'] as String?,
    maskedPhone: j['maskedPhone'] as String?,
    reported: (j['reported'] as bool?) ?? false,
  );

  final String id;
  final bool sent;
  final DateTime at;
  final String? reason;

  /// Durum ekranı için yalnızca maskeli numara (`+90 5** *** **67`).
  final String? maskedPhone;

  /// Sonuç hub'a ulaştı mı?
  final bool reported;

  SendRecord markReported() => SendRecord(
    id: id,
    sent: sent,
    at: at,
    reason: reason,
    maskedPhone: maskedPhone,
    reported: true,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'sent': sent,
    'at': at.toUtc().toIso8601String(),
    if (reason != null) 'reason': reason,
    if (maskedPhone != null) 'maskedPhone': maskedPhone,
    'reported': reported,
  };
}

abstract class GatewayStore {
  Future<GatewayConfig?> readConfig();
  Future<void> writeConfig(GatewayConfig? config);
  Future<List<SendRecord>> readLog();
  Future<void> writeLog(List<SendRecord> log);
  Future<String?> readLanguage();
  Future<void> writeLanguage(String code);
}

/// Günlükte tutulan en fazla kayıt; eskiler atılır.
const maxLogEntries = 500;

/// Testler için bellekte.
class MemoryGatewayStore implements GatewayStore {
  GatewayConfig? config;
  List<SendRecord> log = [];
  String? language;

  @override
  Future<GatewayConfig?> readConfig() async => config;
  @override
  Future<void> writeConfig(GatewayConfig? c) async => config = c;
  @override
  Future<List<SendRecord>> readLog() async => List.of(log);
  @override
  Future<void> writeLog(List<SendRecord> l) async => log = List.of(l);
  @override
  Future<String?> readLanguage() async => language;
  @override
  Future<void> writeLanguage(String code) async => language = code;
}

/// Android Keystore ile şifreli depo (`flutter_secure_storage`).
class SecureGatewayStore implements GatewayStore {
  SecureGatewayStore([FlutterSecureStorage? storage])
    : _s = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _s;
  static const _config = 'gateway.config';
  static const _log = 'gateway.log';
  static const _lang = 'gateway.language';

  @override
  Future<GatewayConfig?> readConfig() async {
    final raw = await _s.read(key: _config);
    return raw == null
        ? null
        : GatewayConfig.fromJson(jsonDecode(raw) as Map<String, Object?>);
  }

  @override
  Future<void> writeConfig(GatewayConfig? c) => c == null
      ? _s.delete(key: _config)
      : _s.write(key: _config, value: jsonEncode(c.toJson()));

  @override
  Future<List<SendRecord>> readLog() async {
    final raw = await _s.read(key: _log);
    if (raw == null) return [];
    return [
      for (final r in jsonDecode(raw) as List<Object?>)
        SendRecord.fromJson(r! as Map<String, Object?>),
    ];
  }

  @override
  Future<void> writeLog(List<SendRecord> log) =>
      _s.write(key: _log, value: jsonEncode([for (final r in log) r.toJson()]));

  @override
  Future<String?> readLanguage() => _s.read(key: _lang);

  @override
  Future<void> writeLanguage(String code) => _s.write(key: _lang, value: code);
}
