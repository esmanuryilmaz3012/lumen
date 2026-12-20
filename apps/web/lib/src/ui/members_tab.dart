/// Sınıf ekranındaki "Üyeler" sekmesi (A-3, ADR-035): öğrenci/veli ekleme ve
/// çıkarma, davet kodu, veli dili/iletişim tercihi ve SMS velisinin numarası.
/// Davet kodu yalnızca bir kez gösterilir, saklanmaz. Numara yalnızca maskeli
/// görünür. Hub bağlantısı gerekir.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/web_access.dart';
import '../i18n.dart';
import '../members/class_members.dart';
import '../storage/local_data.dart';
import 'common.dart';

class MembersTab extends StatefulWidget {
  const MembersTab({super.key, required this.roster, required this.classId});

  final Roster roster;
  final String classId;

  @override
  State<MembersTab> createState() => _MembersTabState();
}

class _MembersTabState extends State<MembersTab> {
  Map<String, String> _phones = const {};
  String? _error;
  bool _started = false;

  ClassMembers get _members =>
      ClassMembers(AppScope.of(context).access, widget.classId);

  WebAccount get _account => AppScope.of(context).session!.account;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_loadPhones());
  }

  Future<void> _loadPhones() async {
    try {
      final p = await _members.phones(_account);
      if (mounted) {
        setState(() {
          _phones = p;
          _error = null;
        });
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = _errorText(e));
    }
  }

  String _errorText(Object e) => switch (e) {
    SignInError() => signInMessage(context, e),
    MemberRejected(code: 'invalid_phone') => context.t(
      WebKeys.membersInvalidPhone,
    ),
    MemberRejected(:final code) => context.t(WebKeys.membersRejected, {
      'code': code,
    }),
    _ => context.t(WebKeys.membersRejected, {'code': 'error'}),
  };

  /// Hub işlemi; roster değiştiyse ardından eşitlenir (imzalı yeni roster).
  Future<T?> _run<T>(
    Future<T> Function() f, {
    bool rosterChanges = true,
  }) async {
    final app = AppScope.of(context);
    try {
      final r = await withBusy(context, () async {
        final r = await f();
        if (rosterChanges) await app.sync();
        return r;
      });
      return r;
    } on Object catch (e) {
      if (mounted) showMessage(context, _errorText(e));
      return null;
    }
  }

  Future<void> _showInvite(InviteCode? code) async {
    if (code == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _InviteDialog(code: code),
    );
  }

  Future<void> _addStudent() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NameDialog(),
    );
    if (name == null || !mounted) return;
    final code = await _run(() => _members.addStudent(_account, name));
    await _showInvite(code);
  }

  Future<void> _addGuardian(List<RosterMember> students) async {
    final form = await showDialog<_GuardianForm>(
      context: context,
      builder: (_) => _GuardianDialog(students: students),
    );
    if (form == null || !mounted) return;
    final code = await _run(
      () => _members.addGuardian(
        _account,
        name: form.name,
        studentIds: form.studentIds,
        language: form.language,
        contactMode: form.contactMode,
        phone: form.phone,
      ),
    );
    if (form.contactMode == ContactMode.sms) {
      await _loadPhones();
      if (mounted) showMessage(context, context.t(I18nKeys.inviteSmsNone));
    } else {
      await _showInvite(code);
    }
  }

  Future<void> _remove(RosterMember m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(
          context.t(I18nKeys.membersRemoveConfirm, {
            'name': isolated(m.displayName),
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.t(I18nKeys.commonCancel)),
          ),
          FilledButton(
            key: const Key('member-remove-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.t(I18nKeys.membersRemove)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() => _members.remove(_account, m.id));
  }

  Future<void> _renew(RosterMember m) async {
    final code = await _run(
      () => _members.renewInvite(_account, m),
      rosterChanges: false,
    );
    await _showInvite(code);
  }

  Future<void> _edit(RosterMember g) async {
    final r = await showDialog<(String, ContactMode)>(
      context: context,
      builder: (_) => _EditGuardianDialog(guardian: g),
    );
    if (r == null || !mounted) return;
    final (language, mode) = r;
    await _run(
      () => _members.updateGuardian(
        _account,
        g.id,
        language: language == g.language ? null : language,
        contactMode: mode == g.contactMode ? null : mode,
      ),
    );
    await _loadPhones();
  }

  Future<void> _phone(RosterMember g) async {
    final phone = await showDialog<String>(
      context: context,
      builder: (_) => const _PhoneDialog(),
    );
    if (phone == null || !mounted) return;
    await _run(
      () => _members.setPhone(_account, g.id, phone),
      rosterChanges: false,
    );
    await _loadPhones();
  }

  Future<void> _deletePhone(RosterMember g) async {
    await _run(
      () => _members.deletePhone(_account, g.id),
      rosterChanges: false,
    );
    await _loadPhones();
  }

  @override
  Widget build(BuildContext context) {
    final members = widget.roster.members;
    final students = [
      for (final m in members)
        if (m.role == MemberRole.student) m,
    ]..sort((a, b) => a.displayName.compareTo(b.displayName));
    final guardians = [
      for (final m in members)
        if (m.role == MemberRole.guardian) m,
    ]..sort((a, b) => a.displayName.compareTo(b.displayName));
    final names = {for (final s in students) s.id: s.displayName};
    final theme = Theme.of(context);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(context.t(WebKeys.membersHint)),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  key: const Key('members-error'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('member-add-student'),
                  icon: const Icon(Icons.person_add_alt),
                  label: Text(context.t(I18nKeys.membersAddStudent)),
                  onPressed: _addStudent,
                ),
                OutlinedButton.icon(
                  key: const Key('member-add-guardian'),
                  icon: const Icon(Icons.family_restroom),
                  label: Text(context.t(I18nKeys.membersAddGuardian)),
                  onPressed: students.isEmpty
                      ? null
                      : () => _addGuardian(students),
                ),
              ],
            ),
            if (students.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(context.t(I18nKeys.membersNoStudentsYet)),
              ),
            const SizedBox(height: 16),
            Text(
              context.t(WebKeys.membersStudents),
              style: theme.textTheme.titleMedium,
            ),
            for (final s in students)
              Card(
                key: Key('member-${s.id}'),
                child: ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(isolated(s.displayName)),
                  trailing: _MemberMenu(
                    id: s.id,
                    actions: [
                      (WebKeys.membersRenewInvite, () => _renew(s)),
                      (I18nKeys.membersRemove, () => _remove(s)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              context.t(WebKeys.membersGuardians),
              style: theme.textTheme.titleMedium,
            ),
            for (final g in guardians)
              Card(
                key: Key('member-${g.id}'),
                child: ListTile(
                  leading: const Icon(Icons.family_restroom),
                  title: Text(isolated(g.displayName)),
                  subtitle: Wrap(
                    key: Key('member-info-${g.id}'),
                    spacing: 6,
                    children: [
                      Text(
                        [
                          context.t(I18nKeys.membersGuardianOf, {
                            'names': g.linkedStudentIds
                                .map((id) => isolated(names[id] ?? id))
                                .join(', '),
                          }),
                          localeFor(g.language).nativeName,
                          context.t(
                            g.contactMode == ContactMode.sms
                                ? I18nKeys.membersContactSms
                                : I18nKeys.membersContactApp,
                          ),
                        ].join(' · '),
                      ),
                      if (g.contactMode == ContactMode.sms) ...[
                        const Text('·'),
                        if (_phones[g.id] case final p?)
                          PhoneText(p, key: Key('member-phone-${g.id}'))
                        else
                          Text(context.t(WebKeys.membersPhoneNone)),
                      ],
                    ],
                  ),
                  trailing: _MemberMenu(
                    id: g.id,
                    actions: [
                      (WebKeys.membersEdit, () => _edit(g)),
                      if (g.contactMode == ContactMode.sms) ...[
                        (WebKeys.membersPhoneSet, () => _phone(g)),
                        if (_phones[g.id] != null)
                          (WebKeys.membersPhoneDelete, () => _deletePhone(g)),
                      ] else
                        (WebKeys.membersRenewInvite, () => _renew(g)),
                      (I18nKeys.membersRemove, () => _remove(g)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Üye satırının işlem menüsü. Öğe anahtarı: `member-<id>-<metin anahtarı>`.
class _MemberMenu extends StatelessWidget {
  const _MemberMenu({required this.id, required this.actions});

  final String id;
  final List<(String, VoidCallback)> actions;

  @override
  Widget build(BuildContext context) => PopupMenuButton<int>(
    key: Key('member-menu-$id'),
    onSelected: (i) => actions[i].$2(),
    itemBuilder: (_) => [
      for (var i = 0; i < actions.length; i++)
        PopupMenuItem(
          key: Key('member-$id-${actions[i].$1}'),
          value: i,
          child: Text(context.t(actions[i].$1)),
        ),
    ],
  );
}

class _InviteDialog extends StatelessWidget {
  const _InviteDialog({required this.code});

  final InviteCode code;

  @override
  Widget build(BuildContext context) {
    final e = code.expiresAt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final date =
        '${two(e.day)}.${two(e.month)}.${e.year} ${two(e.hour)}:${two(e.minute)}';
    return AlertDialog(
      title: Text(context.t(I18nKeys.inviteTitle)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t(I18nKeys.inviteInstructions, {
              'name': isolated(code.memberName),
            }),
          ),
          const SizedBox(height: 12),
          // Kod her dilde soldan sağa okunur.
          SelectableText(
            code.code,
            key: const Key('invite-code'),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
              letterSpacing: 6,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 12),
          Text(context.t(I18nKeys.inviteExpires, {'date': isolated(date)})),
          Text(
            context.t(I18nKeys.inviteOnce),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
      actions: [
        FilledButton(
          key: const Key('invite-done'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.t(I18nKeys.inviteDone)),
        ),
      ],
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _name = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _ok() {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = context.t(I18nKeys.membersNameRequired));
      return;
    }
    Navigator.of(context).pop(_name.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t(I18nKeys.membersAddStudent)),
    content: SizedBox(
      width: 400,
      child: TextField(
        key: const Key('member-name'),
        controller: _name,
        autofocus: true,
        decoration: InputDecoration(
          labelText: context.t(I18nKeys.membersName),
          errorText: _error,
        ),
        onSubmitted: (_) => _ok(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.t(I18nKeys.commonCancel)),
      ),
      FilledButton(
        key: const Key('member-name-ok'),
        onPressed: _ok,
        child: Text(context.t(I18nKeys.commonSave)),
      ),
    ],
  );
}

class _GuardianForm {
  const _GuardianForm(
    this.name,
    this.studentIds,
    this.language,
    this.contactMode,
    this.phone,
  );

  final String name;
  final List<String> studentIds;
  final String language;
  final ContactMode contactMode;
  final String? phone;
}

class _GuardianDialog extends StatefulWidget {
  const _GuardianDialog({required this.students});

  final List<RosterMember> students;

  @override
  State<_GuardianDialog> createState() => _GuardianDialogState();
}

class _GuardianDialogState extends State<_GuardianDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final Set<String> _linked = {};
  String? _language;
  ContactMode _mode = ContactMode.app;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _ok() {
    final String? p;
    if (_name.text.trim().isEmpty) {
      p = context.t(I18nKeys.membersNameRequired);
    } else if (_linked.isEmpty) {
      p = context.t(I18nKeys.membersLinkedRequired);
    } else {
      p = null;
    }
    if (p != null) {
      setState(() => _error = p);
      return;
    }
    Navigator.of(context).pop(
      _GuardianForm(
        _name.text.trim(),
        _linked.toList(),
        _language ?? AppScope.of(context).languageCode,
        _mode,
        _mode == ContactMode.sms ? _phone.text : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t(I18nKeys.membersAddGuardian)),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('guardian-name'),
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(
                labelText: context.t(I18nKeys.membersName),
              ),
            ),
            const SizedBox(height: 12),
            Text(context.t(I18nKeys.membersLinked)),
            for (final s in widget.students)
              CheckboxListTile(
                key: Key('guardian-link-${s.id}'),
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                value: _linked.contains(s.id),
                title: Text(isolated(s.displayName)),
                onChanged: (v) => setState(
                  () => v == true ? _linked.add(s.id) : _linked.remove(s.id),
                ),
              ),
            const SizedBox(height: 8),
            _LanguageAndContact(
              language: _language ?? AppScope.of(context).languageCode,
              mode: _mode,
              onLanguage: (v) => setState(() => _language = v),
              onMode: (v) => setState(() => _mode = v),
            ),
            if (_mode == ContactMode.sms)
              TextField(
                key: const Key('guardian-phone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: context.t(WebKeys.membersPhone),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  key: const Key('guardian-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.t(I18nKeys.commonCancel)),
      ),
      FilledButton(
        key: const Key('guardian-ok'),
        onPressed: _ok,
        child: Text(context.t(I18nKeys.commonSave)),
      ),
    ],
  );
}

class _LanguageAndContact extends StatelessWidget {
  const _LanguageAndContact({
    required this.language,
    required this.mode,
    required this.onLanguage,
    required this.onMode,
  });

  final String language;
  final ContactMode mode;
  final ValueChanged<String> onLanguage;
  final ValueChanged<ContactMode> onMode;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(context.t(I18nKeys.membersLanguage)),
          DropdownButton<String>(
            key: const Key('guardian-language'),
            value: language,
            items: [
              for (final l in supportedLocales)
                DropdownMenuItem(value: l.code, child: Text(l.nativeName)),
            ],
            onChanged: (v) => v == null ? null : onLanguage(v),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(context.t(I18nKeys.membersContact)),
      SegmentedButton<ContactMode>(
        key: const Key('guardian-contact'),
        segments: [
          ButtonSegment(
            value: ContactMode.app,
            label: Text(context.t(I18nKeys.membersContactApp)),
          ),
          ButtonSegment(
            value: ContactMode.sms,
            label: Text(context.t(I18nKeys.membersContactSms)),
          ),
        ],
        selected: {mode},
        onSelectionChanged: (s) => onMode(s.first),
      ),
    ],
  );
}

class _EditGuardianDialog extends StatefulWidget {
  const _EditGuardianDialog({required this.guardian});

  final RosterMember guardian;

  @override
  State<_EditGuardianDialog> createState() => _EditGuardianDialogState();
}

class _EditGuardianDialogState extends State<_EditGuardianDialog> {
  late String _language = widget.guardian.language;
  late ContactMode _mode = widget.guardian.contactMode;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(isolated(widget.guardian.displayName)),
    content: SizedBox(
      width: 420,
      child: _LanguageAndContact(
        language: _language,
        mode: _mode,
        onLanguage: (v) => setState(() => _language = v),
        onMode: (v) => setState(() => _mode = v),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.t(I18nKeys.commonCancel)),
      ),
      FilledButton(
        key: const Key('guardian-edit-ok'),
        onPressed: () => Navigator.of(context).pop((_language, _mode)),
        child: Text(context.t(I18nKeys.commonSave)),
      ),
    ],
  );
}

class _PhoneDialog extends StatefulWidget {
  const _PhoneDialog();

  @override
  State<_PhoneDialog> createState() => _PhoneDialogState();
}

class _PhoneDialogState extends State<_PhoneDialog> {
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t(WebKeys.membersPhoneSet)),
    content: SizedBox(
      width: 360,
      child: TextField(
        key: const Key('phone-input'),
        controller: _phone,
        autofocus: true,
        keyboardType: TextInputType.phone,
        textDirection: TextDirection.ltr,
        decoration: InputDecoration(labelText: context.t(WebKeys.membersPhone)),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.t(I18nKeys.commonCancel)),
      ),
      FilledButton(
        key: const Key('phone-ok'),
        onPressed: () => Navigator.of(context).pop(_phone.text),
        child: Text(context.t(I18nKeys.commonSave)),
      ),
    ],
  );
}
