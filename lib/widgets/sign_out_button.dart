import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../screens/welcome_screen.dart';

/// Abmelden mit Rückfrage. Zum Verlassen der App ist das nicht nötig.
class SignOutButton extends StatelessWidget {
  const SignOutButton({super.key});

  Future<void> _signOut(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text(
          'لا تحتاج لتسجيل الخروج عند إغلاق التطبيق. '
          'بعد الخروج تدخل اسمك ورقمك مرة أخرى.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            key: const Key('confirmSignOut'),
            style: FilledButton.styleFrom(minimumSize: const Size(120, 48)),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await AppScope.of(context).signOut();
    if (context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'تسجيل الخروج',
      icon: const Icon(Icons.logout),
      onPressed: () => _signOut(context),
    );
  }
}
