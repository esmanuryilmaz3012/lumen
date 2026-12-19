/// Öğretmen ekranlarının ortak parçaları: gün seçici, sayı biçimi.
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';

/// Tarih satırı: dokununca takvim açılır. Varsayılan olarak geçmiş bir yıl
/// seçilebilir, gelecek seçilemez; [future] ise bugünden bir yıl sonrasına
/// kadar (ödev teslim tarihi).
class DayTile extends StatelessWidget {
  const DayTile({
    super.key,
    required this.day,
    required this.onChanged,
    this.future = false,
    this.labelKey = I18nKeys.attendanceDate,
  });

  /// UTC gece yarısı.
  final DateTime day;
  final ValueChanged<DateTime> onChanged;
  final bool future;

  /// `{date}` parametreli metin anahtarı.
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    final today = AppScope.of(context).today;
    return ListTile(
      leading: const Icon(Icons.calendar_today_outlined),
      title: Text(context.t(labelKey, {'date': formatDay(day)})),
      trailing: const Icon(Icons.edit_calendar_outlined),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime(day.year, day.month, day.day),
          firstDate: future
              ? DateTime(today.year, today.month, today.day)
              : DateTime(today.year - 1, today.month, today.day),
          lastDate: future
              ? DateTime(today.year + 1, today.month, today.day)
              : DateTime(today.year, today.month, today.day),
        );
        if (picked != null) onChanged(dayOf(picked));
      },
    );
  }
}

/// Puanı kısa yazar: tam sayıysa ondalıksız, değilse dilin ayırıcısıyla.
String formatNumber(double v, String languageCode) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v
      .toStringAsFixed(1)
      .replaceAll('.', localeFor(languageCode).decimalSeparator);
}

/// Kullanıcının yazdığı puanı okur; "62,5" de "62.5" de kabul edilir.
double? parseNumber(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));
