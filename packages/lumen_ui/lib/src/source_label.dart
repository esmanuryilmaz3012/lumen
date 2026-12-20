import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';

/// Açıklama ya da YZ çıktısının kaynak etiketi (§4: her zaman gösterilir),
/// ör. "Kaynak: Şablon".
class SourceLabel extends StatelessWidget {
  const SourceLabel({
    super.key,
    required this.source,
    required this.languageCode,
  });

  final OutputSource source;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = translate(source.labelKey, languageCode);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        key: Key('source-${source.name}'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              source == OutputSource.template
                  ? Icons.rule
                  : Icons.auto_awesome_outlined,
              size: 14,
              color: scheme.onSecondaryContainer,
            ),
            const SizedBox(width: 4),
            Text(
              translate(
                I18nKeys.sourceLabel,
                languageCode,
                params: {'source': name},
              ),
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: scheme.onSecondaryContainer),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kaynak etiketli kısa açıklama metni.
class ExplainedText extends StatelessWidget {
  const ExplainedText({
    super.key,
    required this.text,
    required this.source,
    required this.languageCode,
  });

  final String text;
  final OutputSource source;
  final String languageCode;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(text, style: Theme.of(context).textTheme.bodyLarge),
      const SizedBox(height: 4),
      SourceLabel(source: source, languageCode: languageCode),
    ],
  );
}
