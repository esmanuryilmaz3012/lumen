/// Okul yöneticisi (müdür) ekranları (§3.3, ADR-017): giriş, öğretmen ekleme,
/// sınıf açma, sınıfa öğretmen atama ve sınıfların risk durumu (ADR-022).
/// Yalnızca hub'a bağlıyken çalışır; cihaza hiçbir şey kaydedilmez.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/local_auth.dart';
import '../auth/sign_in.dart';
import '../i18n/i18n.dart';
import 'admin_risk_screen.dart';
import 'common.dart';

String adminMessage(BuildContext context, AdminError e) => switch (e.problem) {
  AdminProblem.usernameTaken => context.t(I18nKeys.adminUsernameTaken),
  AdminProblem.invalid => context.t(I18nKeys.adminFailed),
  AdminProblem.sessionEnded => context.t(I18nKeys.adminSessionEnded),
  AdminProblem.unreachable => context.t(I18nKeys.hubUnreachable),
};

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final app = AppScope.of(context);
    if (app.pairing == null) {
      setState(() => _error = context.t(I18nKeys.authNeedsHub));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await app.access.adminLogin(
        _username.text,
        _password.text,
        _pin.text,
      );
      if (!mounted) {
        await session.close();
        return;
      }
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => AdminScreen(session: session)),
      );
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = signInMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(I18nKeys.roleAdmin),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          key: const Key('username'),
          controller: _username,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.authUsername),
          ),
        ),
        TextField(
          key: const Key('password'),
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.authPassword),
          ),
        ),
        PinField(
          key: const Key('pin'),
          controller: _pin,
          label: context.t(I18nKeys.authPin),
          onSubmitted: (_) => _submit(),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _error!,
              key: const Key('error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('submit'),
          onPressed: _busy ? null : _submit,
          child: Text(context.t(I18nKeys.authSignIn)),
        ),
      ],
    ),
  );
}

/// Öğretmen ve sınıf listesi. Geri tuşu ve "Çıkış yap" oturumu kapatır.
class AdminScreen extends StatefulWidget {
  const AdminScreen({required this.session, super.key});

  final AdminSession session;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<TeacherInfo> _teachers = const [];
  List<ClassSummary> _classes = const [];
  List<RiskClassSummary> _riskClasses = const [];

  /// Risk listesi ayrı yüklenir: eski bir hub bu ucu bilmese de (404)
  /// öğretmen ve sınıf yönetimi çalışmaya devam eder.
  String? _riskError;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    widget.session.close();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final teachers = await widget.session.teachers();
      final classes = await widget.session.classes();
      if (!mounted) return;
      setState(() {
        _teachers = teachers;
        _classes = classes;
      });
    } on AdminError catch (e) {
      if (mounted) setState(() => _error = adminMessage(context, e));
    }
    await _reloadRisk();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _reloadRisk() async {
    try {
      final list = await widget.session.riskClasses();
      if (mounted) {
        setState(() {
          _riskClasses = list;
          _riskError = null;
        });
      }
    } on AdminError catch (e) {
      if (!mounted) return;
      setState(() {
        _riskClasses = const [];
        _riskError = e.problem == AdminProblem.invalid
            ? context.t(I18nKeys.adminRiskUnavailable)
            : adminMessage(context, e);
      });
    }
  }

  /// Bir alt ekrandan dönünce listeyi yeniler ve "Kaydedildi" der.
  Future<void> _open(Widget screen) async {
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute<bool>(builder: (_) => screen));
    if (saved != true || !mounted) return;
    showMessage(context, context.t(I18nKeys.adminSaved));
    await _reload();
  }

  Future<void> _assign(ClassSummary c) async {
    final free = [
      for (final t in _teachers)
        if (!c.teacherIds.contains(t.id)) t,
    ];
    if (free.isEmpty) {
      showMessage(context, context.t(I18nKeys.adminNoneLeft));
      return;
    }
    final picked = await showDialog<TeacherInfo>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('${ctx.t(I18nKeys.adminAssignTeacher)} · ${c.name}'),
        children: [
          for (final t in free)
            SimpleDialogOption(
              key: Key('pick-${t.username}'),
              onPressed: () => Navigator.of(ctx).pop(t),
              child: Text('${t.displayName} (${t.username})'),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    try {
      await widget.session.addTeacher(c.id, picked.id);
      if (!mounted) return;
      showMessage(context, context.t(I18nKeys.adminSaved));
      await _reload();
    } on AdminError catch (e) {
      if (mounted) showMessage(context, adminMessage(context, e));
    }
  }

  String _teacherNames(ClassSummary c) {
    final byId = {for (final t in _teachers) t.id: t.displayName};
    return [for (final id in c.teacherIds) byId[id] ?? id].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LumenScaffold(
      title: context.t(I18nKeys.roleAdmin),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: Text(
                widget.session.displayName,
                style: theme.textTheme.titleLarge,
              ),
            ),
            Text(context.t(I18nKeys.adminHint)),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _error!,
                  key: const Key('error'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            _Section(
              title: context.t(I18nKeys.adminTeachers),
              action: FilledButton.tonalIcon(
                key: const Key('add-teacher'),
                icon: const Icon(Icons.person_add_alt),
                label: Text(context.t(I18nKeys.adminAddTeacher)),
                onPressed: () =>
                    _open(AddTeacherScreen(session: widget.session)),
              ),
            ),
            if (!_loading && _teachers.isEmpty)
              Text(context.t(I18nKeys.adminNoTeachers)),
            for (final t in _teachers)
              Card(
                child: ListTile(
                  key: Key('teacher-${t.username}'),
                  leading: const Icon(Icons.person_outline),
                  title: Text(t.displayName),
                  subtitle: Text(t.username),
                ),
              ),
            const SizedBox(height: 16),
            _Section(
              title: context.t(I18nKeys.adminClasses),
              action: FilledButton.tonalIcon(
                key: const Key('add-class'),
                icon: const Icon(Icons.add),
                label: Text(context.t(I18nKeys.adminAddClass)),
                onPressed: () => _teachers.isEmpty
                    ? showMessage(
                        context,
                        context.t(I18nKeys.adminTeacherFirst),
                      )
                    : _open(
                        AddClassScreen(
                          session: widget.session,
                          teachers: _teachers,
                        ),
                      ),
              ),
            ),
            if (!_loading && _classes.isEmpty)
              Text(context.t(I18nKeys.adminNoClasses)),
            for (final c in _classes)
              Card(
                child: ListTile(
                  key: Key('class-${c.name}'),
                  leading: const Icon(Icons.meeting_room_outlined),
                  title: Text(c.name),
                  subtitle: Text(_teacherNames(c)),
                  trailing: IconButton(
                    key: Key('assign-${c.name}'),
                    tooltip: context.t(I18nKeys.adminAssignTeacher),
                    icon: const Icon(Icons.person_add_alt),
                    onPressed: () => _assign(c),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                context.t(I18nKeys.adminRiskTitle),
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (_riskError != null)
              Text(
                _riskError!,
                key: const Key('risk-error'),
                style: TextStyle(color: theme.colorScheme.error),
              )
            else if (!_loading && _riskClasses.isEmpty)
              Text(context.t(I18nKeys.adminNoClasses)),
            for (final c in _riskClasses)
              Card(
                child: ListTile(
                  key: Key('risk-class-${c.id}'),
                  leading: const Icon(Icons.traffic_outlined),
                  title: Text(c.name),
                  subtitle: Text(
                    context.t(I18nKeys.adminRiskStudents, {
                      'count': c.studentCount,
                    }),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AdminClassRiskScreen(
                        session: widget.session,
                        classId: c.id,
                        className: c.name,
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              key: const Key('sign-out'),
              icon: const Icon(Icons.logout),
              label: Text(context.t(I18nKeys.authSignOut)),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.action});

  final String title;
  final Widget action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        action,
      ],
    ),
  );
}

/// Öğretmen hesabı açma. Kurallar hub'daki ile aynıdır (ADR-014).
class AddTeacherScreen extends StatefulWidget {
  const AddTeacherScreen({required this.session, super.key});

  final AdminSession session;

  @override
  State<AddTeacherScreen> createState() => _AddTeacherScreenState();
}

class _AddTeacherScreenState extends State<AddTeacherScreen> {
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _password.dispose();
    _pin.dispose();
    super.dispose();
  }

  String? _problem() {
    if (_name.text.trim().isEmpty) {
      return context.t(I18nKeys.adminNameRequired);
    }
    if (!isValidUsername(_username.text)) {
      return context.t(I18nKeys.adminUsernameRule);
    }
    if (!isValidPassword(_password.text)) {
      return context.t(I18nKeys.adminPasswordRule);
    }
    if (!isValidPin(_pin.text)) return context.t(I18nKeys.authPinRule);
    return null;
  }

  Future<void> _submit() async {
    final problem = _problem();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.createTeacher(
        username: _username.text,
        displayName: _name.text,
        password: _password.text,
        pin: _pin.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on AdminError catch (e) {
      if (mounted) setState(() => _error = adminMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(I18nKeys.adminAddTeacher),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          key: const Key('display-name'),
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.adminDisplayName),
          ),
        ),
        TextField(
          key: const Key('username'),
          controller: _username,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.authUsername),
            helperText: context.t(I18nKeys.adminUsernameRule),
            helperMaxLines: 3,
          ),
        ),
        TextField(
          key: const Key('password'),
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.authPassword),
            helperText: context.t(I18nKeys.adminPasswordRule),
          ),
        ),
        PinField(
          key: const Key('pin'),
          controller: _pin,
          label: context.t(I18nKeys.authPin),
          onSubmitted: (_) => _submit(),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _error!,
              key: const Key('error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('save'),
          onPressed: _busy ? null : _submit,
          child: Text(context.t(I18nKeys.commonSave)),
        ),
      ],
    ),
  );
}

/// Sınıf açma: ad + en az bir öğretmen.
class AddClassScreen extends StatefulWidget {
  const AddClassScreen({
    required this.session,
    required this.teachers,
    super.key,
  });

  final AdminSession session;
  final List<TeacherInfo> teachers;

  @override
  State<AddClassScreen> createState() => _AddClassScreenState();
}

class _AddClassScreenState extends State<AddClassScreen> {
  final _name = TextEditingController();
  final _picked = <String>{};
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final problem = _name.text.trim().isEmpty
        ? context.t(I18nKeys.adminNameRequired)
        : _picked.isEmpty
        ? context.t(I18nKeys.adminPickOne)
        : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.createClass(_name.text, [
        for (final t in widget.teachers)
          if (_picked.contains(t.id)) t.id,
      ]);
      if (mounted) Navigator.of(context).pop(true);
    } on AdminError catch (e) {
      if (mounted) setState(() => _error = adminMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(I18nKeys.adminAddClass),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          key: const Key('class-name'),
          controller: _name,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.adminClassName),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          context.t(I18nKeys.adminPickTeachers),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        for (final t in widget.teachers)
          CheckboxListTile(
            key: Key('check-${t.username}'),
            value: _picked.contains(t.id),
            title: Text(t.displayName),
            subtitle: Text(t.username),
            onChanged: (v) => setState(
              () => v == true ? _picked.add(t.id) : _picked.remove(t.id),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _error!,
              key: const Key('error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('save'),
          onPressed: _busy ? null : _submit,
          child: Text(context.t(I18nKeys.commonSave)),
        ),
      ],
    ),
  );
}
