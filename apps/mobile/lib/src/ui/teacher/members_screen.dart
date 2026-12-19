/// Öğrenciler ve veliler (Adım 6): ekle, çıkar, davet kodu, veli rızası.
///
/// Roster değişikliği hub imzası gerektirir; hub'a bağlı değilken ekleme ve
/// çıkarma düğmeleri kapalıdır ve nedeni yazılır (ADR-018). Veli rızası bir
/// olaydır; çevrimdışı da kaydedilir (KVKK, §10).
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/sign_in.dart';
import '../../i18n/i18n.dart';
import '../common.dart';

class MembersScreen extends StatelessWidget {
  const MembersScreen({super.key, required this.classId});

  final String classId;

  Future<void> _remove(BuildContext context, RosterMember m) async {
    final app = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(
          c.t(I18nKeys.membersRemoveConfirm, {'name': m.displayName}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(c.t(I18nKeys.commonCancel)),
          ),
          FilledButton(
            key: const Key('confirm-remove'),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(c.t(I18nKeys.membersRemove)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await app.removeMember(classId, m.id);
    } on SignInError catch (e) {
      if (context.mounted) showMessage(context, signInMessage(context, e));
    }
  }

  Future<void> _setConsent(
    BuildContext context,
    String studentId,
    String guardianId,
    bool granted,
  ) async {
    final app = AppScope.of(context);
    try {
      await app.record(classId, [
        (
          EventTypes.consent,
          {
            'studentId': studentId,
            'guardianId': guardianId,
            'granted': granted,
          },
        ),
      ]);
    } on SignInError catch (e) {
      if (context.mounted) showMessage(context, signInMessage(context, e));
    }
  }

  void _add(BuildContext context, MemberRole role) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AddMemberScreen(classId: classId, role: role),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final online = app.hubReachable == true;
    final members = app.roster(classId)?.members ?? const <RosterMember>[];
    final students = app.students(classId);
    final names = {for (final m in members) m.id: m.displayName};
    final guardians = [
      for (final m in members)
        if (m.role == MemberRole.guardian) m,
    ]..sort((a, b) => a.displayName.compareTo(b.displayName));
    final log = app.eventLog(classId);
    final text = Theme.of(context).textTheme;

    Widget removeButton(RosterMember m) => IconButton(
      key: Key('remove-${m.id}'),
      icon: const Icon(Icons.person_remove_outlined),
      tooltip: context.t(I18nKeys.membersRemove),
      onPressed: online ? () => _remove(context, m) : null,
    );

    return LumenScaffold(
      title: context.t(I18nKeys.teacherStudents),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!online)
            Card(
              key: const Key('needs-hub'),
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: ListTile(
                leading: const Icon(Icons.wifi_off),
                title: Text(context.t(I18nKeys.membersNeedsHub)),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('add-student'),
                icon: const Icon(Icons.person_add_alt),
                label: Text(context.t(I18nKeys.membersAddStudent)),
                onPressed: online
                    ? () => _add(context, MemberRole.student)
                    : null,
              ),
              FilledButton.tonalIcon(
                key: const Key('add-guardian'),
                icon: const Icon(Icons.family_restroom),
                label: Text(context.t(I18nKeys.membersAddGuardian)),
                onPressed: online && students.isNotEmpty
                    ? () => _add(context, MemberRole.guardian)
                    : null,
              ),
            ],
          ),
          if (students.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(context.t(I18nKeys.membersNoStudentsYet)),
            ),
          const SizedBox(height: 16),
          Text(context.t(I18nKeys.roleStudent), style: text.titleMedium),
          if (students.isEmpty) Text(context.t(I18nKeys.commonEmpty)),
          for (final s in students)
            ListTile(
              key: Key('member-${s.id}'),
              leading: const Icon(Icons.person_outline),
              title: Text(s.displayName),
              trailing: removeButton(s),
            ),
          const SizedBox(height: 16),
          Text(context.t(I18nKeys.roleGuardian), style: text.titleMedium),
          if (guardians.isEmpty) Text(context.t(I18nKeys.commonEmpty)),
          for (final g in guardians)
            Card(
              key: Key('member-${g.id}'),
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      g.contactMode == ContactMode.sms
                          ? Icons.sms_outlined
                          : Icons.family_restroom,
                    ),
                    title: Text(g.displayName),
                    subtitle: Text(
                      [
                        context.t(I18nKeys.membersGuardianOf, {
                          'names': [
                            for (final s in g.linkedStudentIds) names[s] ?? s,
                          ].join(', '),
                        }),
                        context.t(
                          g.contactMode == ContactMode.sms
                              ? I18nKeys.membersContactSms
                              : I18nKeys.membersContactApp,
                        ),
                      ].join('\n'),
                    ),
                    trailing: removeButton(g),
                  ),
                  for (final sid in g.linkedStudentIds)
                    SwitchListTile(
                      key: Key('consent-${g.id}-$sid'),
                      title: Text(context.t(I18nKeys.consentLabel)),
                      subtitle: Text(
                        context.t(I18nKeys.consentFor, {
                          'student': names[sid] ?? sid,
                        }),
                      ),
                      value: hasGuardianConsent(log, sid, g.id),
                      onChanged: (v) => _setConsent(context, sid, g.id, v),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Öğrenci ya da veli ekle; başarılıysa davet kodu ekranına geçer.
class AddMemberScreen extends StatefulWidget {
  const AddMemberScreen({super.key, required this.classId, required this.role});

  final String classId;
  final MemberRole role;

  @override
  State<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends State<AddMemberScreen> {
  final _name = TextEditingController();
  final _linked = <String>{};
  String? _language;
  ContactMode _contact = ContactMode.app;
  bool _saving = false;
  String? _error;

  bool get _guardian => widget.role == MemberRole.guardian;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _language ??= AppScope.of(context).languageCode;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final name = _name.text.trim();
    String? problem;
    if (name.isEmpty) {
      problem = context.t(I18nKeys.membersNameRequired);
    } else if (_guardian && _linked.isEmpty) {
      problem = context.t(I18nKeys.membersLinkedRequired);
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
      final added = await app.addMember(
        widget.classId,
        role: widget.role,
        displayName: name,
        language: _guardian ? _language! : app.languageCode,
        contactMode: _guardian ? _contact : ContactMode.app,
        linkedStudentIds: _guardian ? (_linked.toList()..sort()) : const [],
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => InviteScreen(added: added)),
      );
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = signInMessage(context, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    return LumenScaffold(
      title: context.t(
        _guardian ? I18nKeys.membersAddGuardian : I18nKeys.membersAddStudent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const Key('member-name'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: context.t(I18nKeys.membersName),
            ),
          ),
          if (_guardian) ...[
            const SizedBox(height: 16),
            Text(context.t(I18nKeys.membersLinked), style: text.titleSmall),
            for (final s in app.students(widget.classId))
              CheckboxListTile(
                key: Key('link-${s.id}'),
                title: Text(s.displayName),
                value: _linked.contains(s.id),
                onChanged: (v) => setState(
                  () => v == true ? _linked.add(s.id) : _linked.remove(s.id),
                ),
              ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: const Key('member-language'),
              initialValue: _language,
              decoration: InputDecoration(
                labelText: context.t(I18nKeys.membersLanguage),
              ),
              items: [
                for (final l in supportedLocales)
                  DropdownMenuItem(value: l.code, child: Text(l.nativeName)),
              ],
              onChanged: (v) => setState(() => _language = v),
            ),
            const SizedBox(height: 16),
            Text(context.t(I18nKeys.membersContact), style: text.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<ContactMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: ContactMode.app,
                  label: Text(
                    context.t(I18nKeys.membersContactApp),
                    key: const Key('contact-app'),
                  ),
                ),
                ButtonSegment(
                  value: ContactMode.sms,
                  label: Text(
                    context.t(I18nKeys.membersContactSms),
                    key: const Key('contact-sms'),
                  ),
                ),
              ],
              selected: {_contact},
              onSelectionChanged: (s) => setState(() => _contact = s.first),
            ),
          ],
          if (_error != null) ErrorText(_error!),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('save-member'),
            icon: const Icon(Icons.save_outlined),
            label: Text(context.t(I18nKeys.commonSave)),
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}

/// Ekleme sonrası davet kodu: büyük yazıyla ve son geçerlilik tarihiyle.
/// Hub kodu bir kez verir (yalnızca özeti saklar); ekran kapanınca bir daha
/// gösterilemez.
class InviteScreen extends StatelessWidget {
  const InviteScreen({super.key, required this.added});

  final AddedMember added;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final code = added.inviteCode;
    final expires = added.inviteExpiresAt?.toLocal();
    return LumenScaffold(
      title: context.t(I18nKeys.inviteTitle),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            added.member.displayName,
            style: text.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          if (code == null)
            Text(
              context.t(I18nKeys.inviteSmsNone),
              key: const Key('invite-sms'),
              style: text.titleMedium,
              textAlign: TextAlign.center,
            )
          else ...[
            // Rakamlar her dilde soldan sağa okunur.
            Directionality(
              textDirection: TextDirection.ltr,
              child: SelectableText(
                code.split('').join(' '),
                key: const Key('invite-code'),
                textAlign: TextAlign.center,
                style: text.displayMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 4,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              context.t(I18nKeys.inviteInstructions, {
                'name': added.member.displayName,
              }),
              textAlign: TextAlign.center,
            ),
            if (expires != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  context.t(I18nKeys.inviteExpires, {
                    'date':
                        '${formatDay(expires)} '
                        '${expires.hour.toString().padLeft(2, '0')}:'
                        '${expires.minute.toString().padLeft(2, '0')}',
                  }),
                  textAlign: TextAlign.center,
                ),
              ),
            const SizedBox(height: 8),
            Text(
              context.t(I18nKeys.inviteOnce),
              textAlign: TextAlign.center,
              style: text.bodySmall,
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('invite-done'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.t(I18nKeys.inviteDone)),
          ),
        ],
      ),
    );
  }
}
