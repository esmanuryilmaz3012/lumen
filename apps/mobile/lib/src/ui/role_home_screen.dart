/// Rol ana ekranı: kim, oturum uyarısı, eşitleme. Öğretmen burada sınıflarını
/// görür (Adım 6); öğrenci ve veli kendi ekranlarını (Adım 10).
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/sign_in.dart';
import '../i18n/i18n.dart';
import 'common.dart';
import 'home_screen.dart';
import 'member/guardian_home.dart';
import 'member/student_home.dart';
import 'teacher/class_screen.dart';
import 'transfer_screen.dart';

class RoleHomeScreen extends StatelessWidget {
  const RoleHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final session = app.session;
    if (session == null) {
      // Oturum kapandı (ör. eşitlemede roster'dan çıkarıldı): ana ekrana dön.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          Navigator.of(context).popUntil((r) => r.isFirst);
        }
      });
      return const SizedBox.shrink();
    }
    final a = session.account;
    final warning = switch (session.tokenState) {
      TokenExpiring(:final daysLeft) => context.t(I18nKeys.authTokenExpiring, {
        'days': daysLeft,
      }),
      TokenExpired() => context.t(I18nKeys.authTokenExpired),
      TokenValid() => null,
    };
    return LumenScaffold(
      title: roleName(context, a.role),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (warning != null)
            Card(
              key: const Key('token-warning'),
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const Icon(Icons.warning_amber_outlined),
                title: Text(warning),
              ),
            ),
          ListTile(
            leading: const Icon(Icons.person_outline, size: 40),
            title: Text(
              a.displayName,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            subtitle: a.className == null
                ? null
                : Text(context.t(I18nKeys.roleClass, {'name': a.className!})),
          ),
          const SizedBox(height: 8),
          switch (a.role) {
            MemberRole.teacher => const TeacherClassList(),
            MemberRole.student => const StudentHome(),
            MemberRole.guardian => const GuardianHome(),
          },
          const SizedBox(height: 16),
          const NetworkStatus(),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('sync'),
            icon: const Icon(Icons.sync),
            label: Text(context.t(I18nKeys.sync)),
            onPressed: app.syncing ? null : () => syncNow(context),
          ),
          if (a.role == MemberRole.teacher) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('transfer'),
              icon: const Icon(Icons.qr_code_2),
              label: Text(context.t(I18nKeys.transferTitle)),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const TransferMenuScreen(),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('sign-out'),
            icon: const Icon(Icons.logout),
            label: Text(context.t(I18nKeys.authSignOut)),
            onPressed: () {
              app.signOut();
              Navigator.of(context).popUntil((r) => r.isFirst);
            },
          ),
        ],
      ),
    );
  }
}
