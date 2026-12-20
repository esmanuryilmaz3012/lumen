/// Model çıktısının JSON şeması ve doğrulaması (§4, ADR-005, ADR-043).
///
/// Şemalar Ollama'nın `format` alanına aynen verilir; model yine de
/// uymayabilir, bu yüzden dönen JSON burada ayrıca doğrulanır. Doğrulama
/// başarısızsa çağıran Katman 1 şablon çıktısını kullanır.
library;

/// Desteklenen şema alt kümesi: `type` (object/array/string/number/integer/
/// boolean), `properties`, `required`, `additionalProperties: false`,
/// `items`, `enum`, `maxLength`, `minLength`, `maxItems`.
///
/// Geçerliyse `null`, değilse ilk hatanın açıklamasını döner.
String? validateJson(Object? value, Map<String, Object?> schema,
    [String path = r'$']) {
  final type = schema['type'];
  switch (type) {
    case 'object':
      if (value is! Map) return '$path: nesne bekleniyordu';
      final props = (schema['properties'] as Map?) ?? const {};
      for (final r in (schema['required'] as List?) ?? const []) {
        if (!value.containsKey(r)) return '$path.$r: zorunlu alan yok';
      }
      for (final entry in value.entries) {
        final sub = props[entry.key];
        if (sub == null) {
          if (schema['additionalProperties'] == false) {
            return '$path.${entry.key}: beklenmeyen alan';
          }
          continue;
        }
        final err = validateJson(
          entry.value,
          Map<String, Object?>.from(sub as Map),
          '$path.${entry.key}',
        );
        if (err != null) return err;
      }
    case 'array':
      if (value is! List) return '$path: dizi bekleniyordu';
      final max = schema['maxItems'] as int?;
      if (max != null && value.length > max) return '$path: en fazla $max öğe';
      final items = schema['items'] as Map?;
      if (items != null) {
        for (var i = 0; i < value.length; i++) {
          final err = validateJson(
              value[i], Map<String, Object?>.from(items), '$path[$i]');
          if (err != null) return err;
        }
      }
    case 'string':
      if (value is! String) return '$path: metin bekleniyordu';
      final max = schema['maxLength'] as int?;
      if (max != null && value.length > max) {
        return '$path: en fazla $max karakter';
      }
      final min = schema['minLength'] as int?;
      if (min != null && value.trim().length < min) {
        return '$path: en az $min karakter';
      }
    case 'number':
      if (value is! num) return '$path: sayı bekleniyordu';
    case 'integer':
      if (value is! int) return '$path: tam sayı bekleniyordu';
    case 'boolean':
      if (value is! bool) return '$path: mantıksal değer bekleniyordu';
    default:
      return '$path: desteklenmeyen şema türü $type';
  }
  final allowed = schema['enum'] as List?;
  if (allowed != null && !allowed.contains(value)) {
    return '$path: izin verilen değerlerden biri değil';
  }
  return null;
}

/// Sağlık ve aile durumu terimleri (tr/ar/en). Model çıktısı bunlardan birini
/// içerirse reddedilir (§4: "Sağlık veya aile durumu hakkında kesin çıkarım
/// yapılmaz", §10). Terimler kelime başında aranır; Türkçe eklerle de yakalanır
/// ("hastalığı", "ilaçlar").
const forbiddenTerms = <String>[
  // Türkçe
  'sağlık', 'hasta', 'ilaç', 'tedavi', 'doktor',
  'psikolo', 'psikiyat', 'depresyon', 'engelli', 'boşan', 'aile içi',
  'aile durum', 'aile sorun', 'ailevi', 'şiddet', 'istismar', 'vefat',
  'ölüm', 'hamile',
  // Arapça
  'صحة', 'صحي', 'مرض', 'مريض', 'دواء', 'علاج', 'طبيب', 'مستشفى', 'نفسي',
  'اكتئاب', 'طلاق', 'عنف', 'وفاة', 'الوضع العائلي', 'مشاكل عائلية', 'حامل',
  // İngilizce
  'health', 'illness', 'sick', 'disease', 'medic', 'doctor', 'hospital',
  'therap', 'psych', 'depress', 'disabilit', 'divorc', 'domestic', 'abuse',
  'violence', 'death', 'died', 'pregnan', 'family situation',
  'family problem', 'family issue',
];

/// [text] içinde, [allowedSource] içinde geçmeyen bir yasak terim varsa onu
/// döner. Çeviri ve ders notu gibi öğretmenin kendi metninden gelen
/// terimler (ör. "doktor" konulu bir ders) serbesttir; model yalnızca yeni
/// bir sağlık/aile ifadesi ekleyemez.
String? forbiddenTermIn(String text, {String allowedSource = ''}) {
  final hay = _normalize(text);
  final src = _normalize(allowedSource);
  for (final term in forbiddenTerms) {
    final t = _normalize(term);
    if (_containsAtWordStart(hay, t) && !_containsAtWordStart(src, t)) {
      return term;
    }
  }
  return null;
}

/// JSON değerinin içindeki tüm metinleri birleştirir (yasak terim taraması için).
String allStrings(Object? value) => switch (value) {
      final String s => s,
      final Map<Object?, Object?> m => m.values.map(allStrings).join('\n'),
      final List<Object?> l => l.map(allStrings).join('\n'),
      _ => '',
    };

String _normalize(String s) => s
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll(RegExp(r'\s+'), ' ');

final _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);

final _arabic = RegExp(r'[\u0600-\u06FF]');

bool _containsAtWordStart(String hay, String term) {
  // Arapçada tanım edatı ve bağlaçlar kelimeye bitişik yazılır ("المرض",
  // "وطلاق"); bu yüzden Arapça terimler her konumda aranır.
  if (_arabic.hasMatch(term)) return hay.contains(term);
  var i = hay.indexOf(term);
  while (i >= 0) {
    if (i == 0 || !_letter.hasMatch(hay[i - 1])) return true;
    i = hay.indexOf(term, i + 1);
  }
  return false;
}
