/// SMS gönderimi: Android'de `SmsManager` (Kotlin, `MethodChannel`).
library;

import 'package:flutter/services.dart';

/// Gönderim sonucu. [reason] hub'a giden kısa koddur (ör. `no_service`).
class SendOutcome {
  const SendOutcome.sent() : sent = true, reason = null;
  const SendOutcome.failed(String this.reason) : sent = false;

  final bool sent;
  final String? reason;
}

abstract class SmsSender {
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<SendOutcome> send(String phone, String text);
}

/// `android/app/src/main/kotlin/.../MainActivity.kt` içindeki kanal.
class AndroidSmsSender implements SmsSender {
  static const _channel = MethodChannel('lumen/sms');

  @override
  Future<bool> hasPermission() async =>
      await _channel.invokeMethod<bool>('hasPermission') ?? false;

  @override
  Future<bool> requestPermission() async =>
      await _channel.invokeMethod<bool>('requestPermission') ?? false;

  @override
  Future<SendOutcome> send(String phone, String text) async {
    try {
      final r = await _channel.invokeMethod<String>('send', {
        'phone': phone,
        'text': text,
      });
      return r == 'sent'
          ? const SendOutcome.sent()
          : SendOutcome.failed(r ?? 'unknown');
    } on PlatformException catch (e) {
      return SendOutcome.failed(
        RegExp(r'^[a-z0-9_]{1,40}$').hasMatch(e.code)
            ? e.code
            : 'platform_error',
      );
    }
  }
}
