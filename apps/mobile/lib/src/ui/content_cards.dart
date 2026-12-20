/// Ödev satırı ve ders notu kartı. Öğretmenin içerik ekranı ile öğrenci ve
/// veli ekranları aynı kartı gösterir (Adım 6, Adım 10).
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../i18n/i18n.dart';
import 'common.dart';
import 'transfer_screen.dart' show QrView;

/// Link açıcı; testlerde değiştirilir.
typedef LinkOpener = Future<bool> Function(Uri url);

Future<bool> openExternally(Uri url) =>
    launchUrl(url, mode: LaunchMode.externalApplication);

/// Linki açar; açılamazsa kullanıcıya söyler.
Future<void> openContentLink(
  BuildContext context,
  LinkOpener openLink,
  String url,
) async {
  var opened = false;
  try {
    opened = await openLink(Uri.parse(url.trim()));
  } on Object {
    opened = false;
  }
  if (!opened && context.mounted) {
    showMessage(context, context.t(I18nKeys.contentOpenFailed));
  }
}

/// Bir ödev satırı: başlık ve teslim tarihi.
class AssignmentTile extends StatelessWidget {
  const AssignmentTile({
    super.key,
    required this.event,
    this.trailing,
    this.large = false,
  });

  final Event event;
  final Widget? trailing;

  /// Öğrenci ekranı için büyük yazı (§5.3).
  final bool large;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final body = event.data['body'] as String? ?? '';
    return Card(
      child: ListTile(
        key: Key('assignment-${event.id}'),
        leading: Icon(Icons.assignment_outlined, size: large ? 36 : null),
        title: Text(
          event.data['title']! as String,
          style: large ? text.titleLarge : null,
        ),
        subtitle: Text(
          [
            context.t(I18nKeys.contentDue, {
              'date': event.data['dueDate']! as String,
            }),
            if (large && body.isNotEmpty) body,
          ].join('\n'),
          style: large ? text.bodyLarge : null,
        ),
        trailing: trailing,
      ),
    );
  }
}

/// Ders notu kartı: başlık, metin ve varsa YouTube linkinin QR'ı ile "Aç".
class LessonNoteCard extends StatelessWidget {
  const LessonNoteCard({
    super.key,
    required this.event,
    required this.openLink,
    this.trailing,
    this.large = false,
  });

  final Event event;
  final LinkOpener openLink;
  final Widget? trailing;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final n = event;
    return Card(
      key: Key('note-${n.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (large) ...[
                  const Icon(Icons.menu_book_outlined, size: 32),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    n.data['title']! as String,
                    style: large ? text.titleLarge : text.titleMedium,
                  ),
                ),
                ?trailing,
              ],
            ),
            if ((n.data['body'] as String? ?? '').isNotEmpty)
              Text(
                n.data['body']! as String,
                style: large ? text.bodyLarge : null,
              ),
            if (n.data['youtubeUrl'] case final String url) ...[
              const SizedBox(height: 12),
              Center(child: QrView(url, size: 180)),
              const SizedBox(height: 8),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  url,
                  style: text.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
              Center(
                child: TextButton.icon(
                  key: Key('open-${n.id}'),
                  icon: const Icon(Icons.open_in_new),
                  label: Text(context.t(I18nKeys.contentOpen)),
                  onPressed: () => openContentLink(context, openLink, url),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
