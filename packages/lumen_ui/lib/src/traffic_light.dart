import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';

/// Trafik ışığının boyu.
enum TrafficLightSize {
  /// Öğrenci ekranındaki tek büyük ışık (§5.3: büyük ve sade).
  xlarge(lamp: 64, gap: 10, pad: 14),

  /// Öğrenci risk görünümündeki genel ışık.
  large(lamp: 44, gap: 8, pad: 10),

  /// Üç parametrenin ışıkları.
  medium(lamp: 26, gap: 5, pad: 6),

  /// Liste satırı (ör. sınıf listesi).
  small(lamp: 11, gap: 3, pad: 4);

  const TrafficLightSize({
    required this.lamp,
    required this.gap,
    required this.pad,
  });

  final double lamp;
  final double gap;
  final double pad;
}

/// Lambaların rengi. Her ekranda aynıdır (§5.1).
abstract final class LumenLightColors {
  static const red = Color(0xFFE53935);
  static const yellow = Color(0xFFFFC107);
  static const green = Color(0xFF43A047);

  /// Açık zemin üstünde okunabilir yazı renkleri.
  static const redText = Color(0xFFC62828);
  static const yellowText = Color(0xFF8A6500);
  static const greenText = Color(0xFF2E7D32);

  static Color lamp(Light l) => switch (l) {
    Light.red => red,
    Light.yellow => yellow,
    Light.green => green,
  };

  static Color text(Light l) => switch (l) {
    Light.red => redText,
    Light.yellow => yellowText,
    Light.green => greenText,
  };
}

/// Gerçek bir trafik ışığı (ADR-018): dikey gövde, üstte kırmızı, ortada sarı,
/// altta yeşil. Yalnızca [light] rengindeki lamba yanar; diğerleri sönüktür.
/// [light] `null` ise (ör. henüz sınav yok) hiçbir lamba yanmaz.
///
/// Renk tek başına bilgi taşımaz: lambanın konumu, altındaki kelime
/// ("KIRMIZI") ve ekran okuyucu etiketi de aynı şeyi söyler.
class TrafficLight extends StatelessWidget {
  const TrafficLight({
    super.key,
    required this.light,
    required this.languageCode,
    this.size = TrafficLightSize.large,
    this.label,
    this.value,
    this.showWord = true,
  });

  final Light? light;
  final String languageCode;
  final TrafficLightSize size;

  /// Üstte gösterilen ad (ör. "Devamsızlık").
  final String? label;

  /// Kelimenin altındaki değer (ör. "14 gün", "Skor: 1,33").
  final String? value;

  /// Altında renk kelimesi yazılsın mı (liste satırında yazılmaz).
  final bool showWord;

  @override
  Widget build(BuildContext context) {
    final word = light == null
        ? translate(I18nKeys.riskValueNoData, languageCode)
        : lightWord(light!, languageCode);
    final text = Theme.of(context).textTheme;
    final big = size.lamp >= TrafficLightSize.large.lamp;
    return Semantics(
      container: true,
      label: [?label, word, ?value].join(', '),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (label != null) ...[
            Text(
              label!,
              textAlign: TextAlign.center,
              style: big ? text.titleMedium : text.labelLarge,
            ),
            SizedBox(height: size.gap),
          ],
          _Housing(light: light, size: size),
          if (showWord) ...[
            SizedBox(height: size.gap),
            Text(
              word,
              key: const Key('traffic-light-word'),
              textAlign: TextAlign.center,
              style: (big ? text.titleLarge : text.labelLarge)?.copyWith(
                fontWeight: FontWeight.bold,
                color: light == null ? null : LumenLightColors.text(light!),
              ),
            ),
          ],
          if (value != null)
            Text(
              value!,
              textAlign: TextAlign.center,
              style: big ? text.titleMedium : text.bodyMedium,
            ),
        ],
      ),
    );
  }
}

class _Housing extends StatelessWidget {
  const _Housing({required this.light, required this.size});

  final Light? light;
  final TrafficLightSize size;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(size.pad),
    decoration: BoxDecoration(
      color: const Color(0xFF263238),
      borderRadius: BorderRadius.circular(size.lamp * 0.6),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Yukarıdan aşağı: kırmızı, sarı, yeşil (gerçek trafik ışığı sırası).
        for (final (i, l) in [
          Light.red,
          Light.yellow,
          Light.green,
        ].indexed) ...[
          if (i > 0) SizedBox(height: size.gap),
          _Lamp(color: l, on: l == light, diameter: size.lamp),
        ],
      ],
    ),
  );
}

class _Lamp extends StatelessWidget {
  const _Lamp({required this.color, required this.on, required this.diameter});

  final Light color;
  final bool on;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final c = LumenLightColors.lamp(color);
    return Container(
      key: Key('lamp-${color.name}-${on ? 'on' : 'off'}'),
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? c : c.withValues(alpha: 0.16),
        boxShadow: on
            ? [
                BoxShadow(
                  color: c.withValues(alpha: 0.7),
                  blurRadius: diameter * 0.5,
                  spreadRadius: diameter * 0.06,
                ),
              ]
            : null,
      ),
    );
  }
}
