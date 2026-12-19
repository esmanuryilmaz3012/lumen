import 'dart:convert';

/// Kanonik JSON: nesne anahtarları sıralı, boşluksuz.
///
/// İmza ve içerik karşılaştırması için kullanılır; her platform aynı
/// veriden aynı baytları üretir (ADR-007).
String canonicalJson(Object? value) => jsonEncode(_canonicalize(value));

Object? _canonicalize(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((k) => k as String).toList()..sort();
    return {for (final k in keys) k: _canonicalize(value[k])};
  }
  if (value is List) {
    return [for (final v in value) _canonicalize(v)];
  }
  if (value is double && value == value.truncateToDouble() && value.isFinite) {
    // 80.0 ile 80 farklı bayt üretmesin: tam sayı değerli double'lar int yazılır.
    return value.toInt();
  }
  return value;
}
