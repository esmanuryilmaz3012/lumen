/// İçerik (Adım 6): ödev ve ders notu. Ders notunda isteğe bağlı YouTube
/// linki QR olarak gösterilir (öğrenci kendi telefonuyla okutur) ve internet
/// varsa "Aç" ile açılır. Yalnızca YouTube linki kabul edilir (ADR-018).
/// Çevrimdışı yazılır; silme bir `delete` olayıdır.
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../auth/sign_in.dart';
import '../../i18n/i18n.dart';
import '../common.dart';
import '../transfer_screen.dart' show QrView;
import 'teacher_common.dart';

/// Link açıcı; testlerde değiştirilir.
typedef LinkOpener = Future<bool> Function(Uri url);

Future<bool> _openExternally(Uri url) =>
    launchUrl(url, mode: LaunchMode.externalApplication);

class ContentScreen extends StatelessWidget {
  const ContentScreen({
    super.key,
    required this.classId,
    this.openLink = _openExternally,
  });

  final String classId;
  final LinkOpener openLink;

  Future<void> _delete(BuildContext context, Event e) async {
    final app = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(c.t(I18nKeys.contentDeleteConfirm)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(c.t(I18nKeys.commonCancel)),
          ),
          FilledButton(
            key: const Key('confirm-delete'),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(c.t(I18nKeys.commonDelete)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await app.record(classId, [
        (EventTypes.delete, {'targetId': e.id}),
      ]);
    } on SignInError catch (err) {
      if (context.mounted) showMessage(context, signInMessage(context, err));
    }
  }

  Future<void> _open(BuildContext context, String url) async {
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

  void _add(BuildContext context, String type) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ContentFormScreen(classId: classId, type: type),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final log = app.eventLog(classId);
    final assignments = assignmentsOf(log);
    final notes = lessonNotesOf(log);
    final text = Theme.of(context).textTheme;

    Widget deleteButton(Event e) => IconButton(
      key: Key('delete-${e.id}'),
      icon: const Icon(Icons.delete_outline),
      tooltip: context.t(I18nKeys.commonDelete),
      onPressed: () => _delete(context, e),
    );

    return LumenScaffold(
      title:
          '${context.t(I18nKeys.teacherContent)} · ${app.className(classId)}',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('add-assignment'),
                icon: const Icon(Icons.assignment_add),
                label: Text(context.t(I18nKeys.contentAddAssignment)),
                onPressed: () => _add(context, EventTypes.assignment),
              ),
              FilledButton.tonalIcon(
                key: const Key('add-note'),
                icon: const Icon(Icons.note_add_outlined),
                label: Text(context.t(I18nKeys.contentAddNote)),
                onPressed: () => _add(context, EventTypes.lessonNote),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(context.t(I18nKeys.contentAssignments), style: text.titleMedium),
          if (assignments.isEmpty) Text(context.t(I18nKeys.commonEmpty)),
          for (final a in assignments)
            Card(
              child: ListTile(
                key: Key('assignment-${a.id}'),
                leading: const Icon(Icons.assignment_outlined),
                title: Text(a.data['title']! as String),
                subtitle: Text(
                  context.t(I18nKeys.contentDue, {
                    'date': a.data['dueDate']! as String,
                  }),
                ),
                trailing: deleteButton(a),
              ),
            ),
          const SizedBox(height: 16),
          Text(context.t(I18nKeys.contentNotes), style: text.titleMedium),
          if (notes.isEmpty) Text(context.t(I18nKeys.commonEmpty)),
          for (final n in notes)
            Card(
              key: Key('note-${n.id}'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            n.data['title']! as String,
                            style: text.titleMedium,
                          ),
                        ),
                        deleteButton(n),
                      ],
                    ),
                    if ((n.data['body'] as String? ?? '').isNotEmpty)
                      Text(n.data['body']! as String),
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
                          onPressed: () => _open(context, url),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Ödev ([EventTypes.assignment]) ya da ders notu ([EventTypes.lessonNote])
/// ekleme formu.
class ContentFormScreen extends StatefulWidget {
  const ContentFormScreen({
    super.key,
    required this.classId,
    required this.type,
  });

  final String classId;
  final String type;

  @override
  State<ContentFormScreen> createState() => _ContentFormScreenState();
}

class _ContentFormScreenState extends State<ContentFormScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _url = TextEditingController();
  DateTime? _due;
  bool _saving = false;
  String? _error;

  bool get _isNote => widget.type == EventTypes.lessonNote;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _due ??= AppScope.of(context).today.add(const Duration(days: 7));
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final title = _title.text.trim();
    final url = _url.text.trim();
    String? problem;
    if (title.isEmpty) {
      problem = context.t(I18nKeys.contentTitleRequired);
    } else if (_isNote && url.isNotEmpty && !isYoutubeUrl(url)) {
      problem = context.t(I18nKeys.contentYoutubeInvalid);
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await app.record(widget.classId, [
        (
          widget.type,
          _isNote
              ? {
                  'classId': widget.classId,
                  'title': title,
                  'body': _body.text.trim(),
                  if (url.isNotEmpty) 'youtubeUrl': url,
                }
              : {
                  'classId': widget.classId,
                  'title': title,
                  'dueDate': formatDay(_due!),
                },
        ),
      ]);
      if (!mounted) return;
      showMessage(context, context.t(I18nKeys.commonSaved));
      Navigator.of(context).pop();
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = signInMessage(context, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(
      _isNote ? I18nKeys.contentAddNote : I18nKeys.contentAddAssignment,
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          key: const Key('content-title'),
          controller: _title,
          maxLength: 120,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.contentTitle),
          ),
        ),
        if (_isNote) ...[
          TextField(
            key: const Key('content-body'),
            controller: _body,
            maxLines: 6,
            maxLength: 2000,
            decoration: InputDecoration(
              labelText: context.t(I18nKeys.contentBody),
            ),
          ),
          TextField(
            key: const Key('content-url'),
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: context.t(I18nKeys.contentYoutube),
              hintText: 'https://youtu.be/…',
            ),
          ),
        ] else
          DayTile(
            key: const Key('content-due'),
            day: _due!,
            future: true,
            labelKey: I18nKeys.contentDue,
            onChanged: (d) => setState(() => _due = d),
          ),
        if (_error != null) ErrorText(_error!),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('save-content'),
          icon: const Icon(Icons.save_outlined),
          label: Text(context.t(I18nKeys.commonSave)),
          onPressed: _saving ? null : _save,
        ),
      ],
    ),
  );
}
