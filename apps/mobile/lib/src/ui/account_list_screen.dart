/// Bir rolün bu cihazdaki hesapları. Hesap seçilir → PIN. Yeni hesap:
/// öğretmen hub'a giriş yapar, öğrenci/veli davet kodu girer.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../i18n/i18n.dart';
import 'activate_screen.dart';
import 'common.dart';
import 'pin_screen.dart';
import 'teacher_login_screen.dart';

class AccountListScreen extends StatelessWidget {
  const AccountListScreen({super.key, required this.role});

  final MemberRole role;

  @override
  Widget build(BuildContext context) {
    final accounts = AppScope.of(context).accountsFor(role);
    final isTeacher = role == MemberRole.teacher;
    return LumenScaffold(
      title: roleName(context, role),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (accounts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                context.t(I18nKeys.authNoAccount),
                textAlign: TextAlign.center,
              ),
            )
          else ...[
            Text(
              context.t(I18nKeys.authChooseAccount),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final a in accounts)
              Card(
                child: ListTile(
                  key: Key('account-${a.id}'),
                  leading: const Icon(Icons.person_outline),
                  title: Text(a.displayName),
                  subtitle: a.className == null ? null : Text(a.className!),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PinScreen(accountId: a.id),
                    ),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const Key('new-account'),
            icon: Icon(isTeacher ? Icons.login : Icons.key_outlined),
            label: Text(
              context.t(
                isTeacher ? I18nKeys.authOtherTeacher : I18nKeys.authHaveInvite,
              ),
            ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => isTeacher
                    ? const TeacherLoginScreen()
                    : const ActivateScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
