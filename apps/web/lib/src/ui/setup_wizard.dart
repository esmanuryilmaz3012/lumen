/// Okul kurulum sihirbazı (A-3, ADR-035): müdür girişi → öğretmenler →
/// sınıflar ve öğretmen atama → sonraki adımlar. Hub'ın kendi ilk kurulumu
/// (anahtar deposu parolası, CA) okul bilgisayarında komut satırında kalır.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/pin.dart';
import '../auth/web_access.dart';
import '../i18n.dart';
import '../school/school_setup.dart';
import 'common.dart';

String setupMessage(BuildContext context, SetupError e) => switch (e.problem) {
  SetupProblem.usernameTaken => context.t(I18nKeys.adminUsernameTaken),
  SetupProblem.invalid => context.t(I18nKeys.adminFailed),
  SetupProblem.sessionEnded => context.t(I18nKeys.adminSessionEnded),
  SetupProblem.unreachable => context.t(I18nKeys.hubUnreachable),
};

/// Müdür girişi. Başarıyla girince sihirbaz bu ekranın yerine geçer.
class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _pin = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final app = AppScope.of(context);
    setState(() => _error = null);
    try {
      final session = await withBusy(
        context,
        () => app.access.adminLogin(_username.text, _password.text, _pin.text),
      );
      _password.clear();
      _pin.clear();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => SetupWizard(
            setup: SchoolSetup(app.access.client, session),
            session: session,
          ),
        ),
      );
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = signInMessage(context, e));
    }
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(WebKeys.setupTitle),
    body: CenteredPage(
      children: [
        SizedBox(
          width: 440,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.t(WebKeys.setupAdminLogin),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(context.t(WebKeys.setupAdminHint)),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _error!,
                        key: const Key('admin-error'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  TextField(
                    key: const Key('admin-username'),
                    controller: _username,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: context.t(I18nKeys.authUsername),
                    ),
                  ),
                  TextField(
                    key: const Key('admin-password'),
                    controller: _password,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: context.t(I18nKeys.authPassword),
                    ),
                  ),
                  TextField(
                    key: const Key('admin-pin'),
                    controller: _pin,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: InputDecoration(
                      labelText: context.t(I18nKeys.authPin),
                    ),
                    onSubmitted: (_) => _signIn(),
                  ),
                  FilledButton(
                    key: const Key('admin-sign-in'),
                    onPressed: _signIn,
                    child: Text(context.t(I18nKeys.authSignIn)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class SetupWizard extends StatefulWidget {
  const SetupWizard({super.key, required this.setup, required this.session});

  final SchoolSetup setup;
  final AdminToken session;

  @override
  State<SetupWizard> createState() => _SetupWizardState();
}

class _SetupWizardState extends State<SetupWizard> {
  int _step = 0;
  List<TeacherInfo>? _teachers;
  List<SchoolClass>? _classes;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final t = await widget.setup.teachers();
      final c = await widget.setup.classes();
      if (!mounted) return;
      setState(() {
        _teachers = t;
        _classes = c;
        _error = null;
      });
    } on SetupError catch (e) {
      if (mounted) setState(() => _error = setupMessage(context, e));
    }
  }

  /// Bir hub işlemini çalıştırır, listeyi yeniler, sonucu bildirir.
  Future<bool> _act(Future<void> Function() f) async {
    try {
      await withBusy(context, f);
      await _load();
      if (mounted) showMessage(context, context.t(I18nKeys.adminSaved));
      return true;
    } on SetupError catch (e) {
      if (mounted) showMessage(context, setupMessage(context, e));
      return false;
    }
  }

  void _exit() => Navigator.of(context).pop();

  String _teacherNames(SchoolClass c) {
    final byId = {for (final t in _teachers ?? const <TeacherInfo>[]) t.id: t};
    return c.teacherIds
        .map((id) => isolated(byId[id]?.displayName ?? id))
        .join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final teachers = _teachers;
    final classes = _classes;
    return LumenScaffold(
      title: context.t(WebKeys.setupTitle),
      actions: [
        TextButton.icon(
          key: const Key('setup-exit'),
          onPressed: _exit,
          icon: const Icon(Icons.logout),
          label: Text(context.t(WebKeys.setupExit)),
        ),
      ],
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                isolated(widget.session.schoolName),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(context.t(WebKeys.setupIntro)),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    key: const Key('setup-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (teachers == null || classes == null)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                Stepper(
                  key: const Key('setup-stepper'),
                  physics: const NeverScrollableScrollPhysics(),
                  currentStep: _step,
                  onStepTapped: (i) => setState(() => _step = i),
                  controlsBuilder: (context, details) => Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        if (details.stepIndex < 2)
                          FilledButton(
                            key: Key('setup-next-${details.stepIndex}'),
                            onPressed: details.onStepContinue,
                            child: Text(context.t(WebKeys.setupNext)),
                          )
                        else
                          FilledButton(
                            key: const Key('setup-finish'),
                            onPressed: _exit,
                            child: Text(context.t(WebKeys.setupExit)),
                          ),
                        if (details.stepIndex > 0)
                          TextButton(
                            onPressed: details.onStepCancel,
                            child: Text(context.t(WebKeys.setupBack)),
                          ),
                      ],
                    ),
                  ),
                  onStepContinue: () => setState(() => _step++),
                  onStepCancel: () => setState(() => _step--),
                  steps: [
                    Step(
                      title: Text(context.t(I18nKeys.adminTeachers)),
                      isActive: _step >= 0,
                      state: teachers.isEmpty
                          ? StepState.indexed
                          : StepState.complete,
                      content: _TeachersStep(
                        teachers: teachers,
                        onAdd: (u, n, p, pin) => _act(
                          () => widget.setup.createTeacher(
                            username: u,
                            displayName: n,
                            password: p,
                            pin: pin,
                          ),
                        ),
                      ),
                    ),
                    Step(
                      title: Text(context.t(I18nKeys.adminClasses)),
                      isActive: _step >= 1,
                      state: classes.isEmpty
                          ? StepState.indexed
                          : StepState.complete,
                      content: _ClassesStep(
                        teachers: teachers,
                        classes: classes,
                        teacherNames: _teacherNames,
                        onCreate: (name, ids) =>
                            _act(() => widget.setup.createClass(name, ids)),
                        onAssign: (classId, teacherId) => _act(
                          () => widget.setup.addTeacher(classId, teacherId),
                        ),
                      ),
                    ),
                    Step(
                      title: Text(context.t(WebKeys.setupDoneTitle)),
                      isActive: _step >= 2,
                      content: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.t(WebKeys.setupTeacherCount, {
                              'teachers': teachers.length,
                              'classes': classes.length,
                            }),
                            key: const Key('setup-summary'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(context.t(WebKeys.setupDoneText)),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeachersStep extends StatefulWidget {
  const _TeachersStep({required this.teachers, required this.onAdd});

  final List<TeacherInfo> teachers;
  final Future<bool> Function(String user, String name, String pw, String pin)
  onAdd;

  @override
  State<_TeachersStep> createState() => _TeachersStepState();
}

class _TeachersStepState extends State<_TeachersStep> {
  final _username = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _pin = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _name.dispose();
    _password.dispose();
    _pin.dispose();
    super.dispose();
  }

  String? _problem() {
    if (_name.text.trim().isEmpty) return context.t(I18nKeys.adminNameRequired);
    if (!isValidUsername(_username.text)) {
      return context.t(I18nKeys.adminUsernameRule);
    }
    if (!isValidPassword(_password.text)) {
      return context.t(I18nKeys.adminPasswordRule);
    }
    if (!isValidPin(_pin.text)) return context.t(I18nKeys.authPinRule);
    return null;
  }

  Future<void> _add() async {
    final p = _problem();
    setState(() => _error = p);
    if (p != null) return;
    final ok = await widget.onAdd(
      _username.text,
      _name.text,
      _password.text,
      _pin.text,
    );
    if (ok) {
      // Şifre ve PIN ekranda kalmaz; öğretmene yüz yüze iletilir.
      _username.clear();
      _name.clear();
      _password.clear();
      _pin.clear();
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.teachers.isEmpty)
        Text(context.t(I18nKeys.adminNoTeachers))
      else
        for (final t in widget.teachers)
          ListTile(
            key: Key('setup-teacher-${t.username}'),
            dense: true,
            leading: const Icon(Icons.person_outline),
            title: Text(isolated(t.displayName)),
            subtitle: Text(isolated(t.username)),
          ),
      const Divider(),
      Text(
        context.t(I18nKeys.adminAddTeacher),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      TextField(
        key: const Key('setup-teacher-name'),
        controller: _name,
        decoration: InputDecoration(
          labelText: context.t(I18nKeys.adminDisplayName),
        ),
      ),
      TextField(
        key: const Key('setup-teacher-username'),
        controller: _username,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: context.t(I18nKeys.authUsername),
          helperText: context.t(I18nKeys.adminUsernameRule),
          helperMaxLines: 2,
        ),
      ),
      TextField(
        key: const Key('setup-teacher-password'),
        controller: _password,
        obscureText: true,
        decoration: InputDecoration(
          labelText: context.t(I18nKeys.authPassword),
          helperText: context.t(I18nKeys.adminPasswordRule),
        ),
      ),
      TextField(
        key: const Key('setup-teacher-pin'),
        controller: _pin,
        obscureText: true,
        keyboardType: TextInputType.number,
        maxLength: 6,
        decoration: InputDecoration(labelText: context.t(I18nKeys.authPin)),
      ),
      if (_error != null)
        Text(
          _error!,
          key: const Key('setup-teacher-error'),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          key: const Key('setup-teacher-add'),
          onPressed: _add,
          icon: const Icon(Icons.person_add_alt),
          label: Text(context.t(I18nKeys.adminAddTeacher)),
        ),
      ),
    ],
  );
}

class _ClassesStep extends StatefulWidget {
  const _ClassesStep({
    required this.teachers,
    required this.classes,
    required this.teacherNames,
    required this.onCreate,
    required this.onAssign,
  });

  final List<TeacherInfo> teachers;
  final List<SchoolClass> classes;
  final String Function(SchoolClass) teacherNames;
  final Future<bool> Function(String name, List<String> teacherIds) onCreate;
  final Future<bool> Function(String classId, String teacherId) onAssign;

  @override
  State<_ClassesStep> createState() => _ClassesStepState();
}

class _ClassesStepState extends State<_ClassesStep> {
  final _name = TextEditingController();
  final Set<String> _picked = {};
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final String? p;
    if (_name.text.trim().isEmpty) {
      p = context.t(I18nKeys.adminNameRequired);
    } else if (_picked.isEmpty) {
      p = context.t(I18nKeys.adminPickOne);
    } else {
      p = null;
    }
    setState(() => _error = p);
    if (p != null) return;
    if (await widget.onCreate(_name.text, _picked.toList())) {
      _name.clear();
      setState(_picked.clear);
    }
  }

  Future<void> _assign(SchoolClass c) async {
    final left = [
      for (final t in widget.teachers)
        if (!c.teacherIds.contains(t.id)) t,
    ];
    if (left.isEmpty) {
      showMessage(context, context.t(I18nKeys.adminNoneLeft));
      return;
    }
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(context.t(I18nKeys.adminAssignTeacher)),
        children: [
          for (final t in left)
            SimpleDialogOption(
              key: Key('setup-assign-pick-${t.username}'),
              onPressed: () => Navigator.of(context).pop(t.id),
              child: Text(isolated(t.displayName)),
            ),
        ],
      ),
    );
    if (picked != null) await widget.onAssign(c.id, picked);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.teachers.isEmpty) {
      return Text(context.t(I18nKeys.adminTeacherFirst));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.classes.isEmpty)
          Text(context.t(I18nKeys.adminNoClasses))
        else
          for (final c in widget.classes)
            ListTile(
              key: Key('setup-class-${c.name}'),
              dense: true,
              leading: const Icon(Icons.groups_outlined),
              title: Text(isolated(c.name)),
              subtitle: Text(
                context.t(WebKeys.setupClassTeachers, {
                  'names': widget.teacherNames(c),
                }),
              ),
              trailing: TextButton(
                key: Key('setup-assign-${c.name}'),
                onPressed: () => _assign(c),
                child: Text(context.t(I18nKeys.adminAssignTeacher)),
              ),
            ),
        const Divider(),
        Text(
          context.t(I18nKeys.adminAddClass),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        TextField(
          key: const Key('setup-class-name'),
          controller: _name,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.adminClassName),
          ),
        ),
        const SizedBox(height: 8),
        Text(context.t(I18nKeys.adminPickTeachers)),
        for (final t in widget.teachers)
          CheckboxListTile(
            key: Key('setup-class-teacher-${t.username}'),
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: _picked.contains(t.id),
            title: Text(isolated(t.displayName)),
            onChanged: (v) => setState(
              () => v == true ? _picked.add(t.id) : _picked.remove(t.id),
            ),
          ),
        if (_error != null)
          Text(
            _error!,
            key: const Key('setup-class-error'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            key: const Key('setup-class-add'),
            onPressed: _create,
            icon: const Icon(Icons.add),
            label: Text(context.t(I18nKeys.adminAddClass)),
          ),
        ),
      ],
    );
  }
}
