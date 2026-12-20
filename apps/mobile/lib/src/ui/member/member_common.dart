/// Öğrenci ve veli ekranlarının ortak parçaları (Adım 10, ADR-019).
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../home_screen.dart' show formatDateTime;

/// "Bilgiler şu tarihe kadar günceldir" (§5.4). Tarih, hub'ın kesiti
/// imzaladığı andır: ekrandaki her şey o andaki duruma göredir.
class DataAsOf extends StatelessWidget {
  const DataAsOf({super.key, required this.slice});

  final MemberSlice? slice;

  @override
  Widget build(BuildContext context) {
    final issued = slice == null ? null : DateTime.tryParse(slice!.issuedAt);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: const Key('data-as-of'),
      color: issued == null ? scheme.errorContainer : null,
      child: ListTile(
        leading: Icon(issued == null ? Icons.sync_problem : Icons.update),
        title: Text(
          issued == null
              ? context.t(I18nKeys.memberNeverSynced)
              : context.t(I18nKeys.memberDataAsOf, {
                  'date': formatDateTime(context, issued.toLocal()),
                }),
        ),
      ),
    );
  }
}

/// İkonlu bölüm başlığı.
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.icon,
    required this.text,
    this.large = false,
  });

  final IconData icon;
  final String text;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: large ? 30 : 24),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: large ? t.headlineSmall : t.titleLarge),
          ),
        ],
      ),
    );
  }
}

/// Puanı yazar: tam sayıysa ondalıksız, değilse dilin ayırıcısıyla bir
/// ondalık ("72,5").
String formatPoints(double v, String languageCode) {
  if (v == v.roundToDouble()) return v.round().toString();
  return v
      .toStringAsFixed(1)
      .replaceAll('.', localeFor(languageCode).decimalSeparator);
}

/// Boş liste yazısı.
class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
  );
}

/// Öğretmenin onaylayıp paylaştığı YZ notları (ADR-020). Kesitte yalnızca bu
/// kişiye yazılmış notlar vardır; not yoksa bölüm hiç gösterilmez.
class TeacherNotes extends StatelessWidget {
  const TeacherNotes({super.key, required this.notes, this.large = false});

  final List<AiNote> notes;
  final bool large;

  @override
  Widget build(BuildContext context) {
    if (notes.isEmpty) return const SizedBox.shrink();
    final lang = AppScope.of(context).languageCode;
    final t = Theme.of(context).textTheme;
    return Column(
      key: const Key('teacher-notes'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          icon: Icons.mark_email_read_outlined,
          text: context.t(I18nKeys.aiNoteTitle),
          large: large,
        ),
        for (final n in notes)
          Card(
            key: Key('teacher-note-${n.id}'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Directionality(
                    textDirection: localeFor(n.locale).isRtl
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: Text(
                      n.text,
                      style: large ? t.titleLarge : t.bodyLarge,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.t(I18nKeys.aiNoteApproved, {
                      'date': formatDateTime(context, n.approvedAt.toLocal()),
                    }),
                    style: t.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SourceLabel(source: n.source, languageCode: lang),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
