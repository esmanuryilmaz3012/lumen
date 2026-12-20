/// Modele gitmeden önce kimliksizleştirme (§4, ADR-005, ADR-043).
///
/// Ad ve soyadlar `[STUDENT-1]`, `[GUARDIAN-1]`, `[TEACHER-1]` gibi kodlarla;
/// telefon, TC kimlik numarası ve e-posta `[PHONE]`, `[ID]`, `[EMAIL]` ile
/// değiştirilir. Kişi id'leri modele hiç gönderilmez. Model çıktısındaki kodlar
/// öğretmene gösterilmeden önce cihazda/hub'da yerel olarak geri çevrilir.
library;

import '../roster/roster.dart';

class Pseudonymizer {
  /// Roster'daki herkesin adı kodlanır; öğrenci, veli ve öğretmen ayrı sayılır.
  factory Pseudonymizer.forRoster(Iterable<RosterMember> members) {
    final counters = <MemberRole, int>{};
    final codes = <String, String>{};
    for (final m in members) {
      final name = m.displayName.trim();
      if (name.isEmpty || codes.containsKey(name)) continue;
      final n = counters[m.role] = (counters[m.role] ?? 0) + 1;
      final prefix = switch (m.role) {
        MemberRole.student => 'STUDENT',
        MemberRole.guardian => 'GUARDIAN',
        MemberRole.teacher => 'TEACHER',
      };
      codes[name] = '[$prefix-$n]';
    }
    return Pseudonymizer._(codes);
  }

  Pseudonymizer._(this._codes) {
    // Önce tam adlar (uzundan kısaya), sonra tek tek ad ve soyadlar: "Ali Kaya"
    // ve metindeki yalnız "Ali" aynı koda gider.
    final entries = <(String, String)>[];
    for (final e in _codes.entries) {
      entries.add((e.key, e.value));
    }
    for (final e in _codes.entries) {
      for (final part in e.key.split(RegExp(r'\s+'))) {
        if (part.length >= 2 && !_codes.containsKey(part)) {
          entries.add((part, e.value));
        }
      }
    }
    entries.sort((a, b) => b.$1.length.compareTo(a.$1.length));
    _patterns = [
      for (final (name, code) in entries)
        (
          RegExp(
            '(?<![\\p{L}\\p{N}])${RegExp.escape(name)}(?![\\p{L}\\p{N}])',
            unicode: true,
            caseSensitive: false,
          ),
          code,
        ),
    ];
  }

  /// Tam ad → kod.
  final Map<String, String> _codes;
  late final List<(RegExp, String)> _patterns;

  static final _email = RegExp(r'[\w.+-]+@[\w-]+(\.[\w-]+)+', unicode: true);
  // 11 haneli TC kimlik numarası (ilk hane 0 değil).
  static final _tc = RegExp(r'(?<!\d)[1-9]\d{10}(?!\d)');
  // Telefon: en az 10 rakam; boşluk, tire, parantez ve baştaki + serbest.
  static final _phone = RegExp(r'(?<![\w])\+?\d[\d\s().-]{8,}\d(?!\w)');

  /// Kişinin kodu (ör. istemde "öğrenci" alanı için). Roster'da yoksa `null`.
  String? codeFor(String displayName) => _codes[displayName.trim()];

  /// Metni kimliksizleştirir.
  String apply(String text) {
    var out = text
        .replaceAll(_email, '[EMAIL]')
        .replaceAll(_tc, '[ID]')
        .replaceAll(_phone, '[PHONE]');
    for (final (re, code) in _patterns) {
      out = out.replaceAll(re, code);
    }
    return out;
  }

  /// Model çıktısındaki kodları gerçek adlara çevirir. Bilinmeyen bir kişi kodu
  /// (model uydurduysa) varsa `null` döner; çağıran şablona düşer.
  String? restore(String text) {
    var out = text;
    final byCode = {for (final e in _codes.entries) e.value: e.key};
    for (final e in byCode.entries) {
      out = out.replaceAll(e.key, e.value);
    }
    if (RegExp(r'\[(STUDENT|GUARDIAN|TEACHER)-\d+\]').hasMatch(out)) {
      return null;
    }
    return out;
  }

  /// JSON değerindeki tüm metinleri geri çevirir; biri başarısızsa `null`.
  Object? restoreJson(Object? value) {
    var failed = false;
    Object? walk(Object? v) {
      switch (v) {
        case final String s:
          final r = restore(s);
          if (r == null) failed = true;
          return r ?? s;
        case final Map<Object?, Object?> m:
          return {for (final e in m.entries) e.key as String: walk(e.value)};
        case final List<Object?> l:
          return [for (final x in l) walk(x)];
        default:
          return v;
      }
    }

    final out = walk(value);
    return failed ? null : out;
  }
}
