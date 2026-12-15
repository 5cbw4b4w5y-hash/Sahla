import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../screens/welcome_screen.dart';
import '../services/push.dart';

/// Seite mit der Datenschutzerklärung (GitHub Pages).
const privacyUrl = 'https://5cbw4b4w5y-hash.github.io/Sahla/privacy.html';

/// Menü oben rechts: Abmelden, Datenschutz, Konto löschen.
class AccountMenu extends StatelessWidget {
  const AccountMenu({super.key});

  Future<void> _toWelcome(BuildContext context) async {
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text(
          'لا تحتاج لتسجيل الخروج عند إغلاق التطبيق. '
          'بعد الخروج تدخل برقم الموبايل مرة أخرى.',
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
    final backend = AppScope.of(context);
    await Push.unregister(backend);
    await backend.signOut();
    if (context.mounted) await _toWelcome(context);
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الحساب'),
        content: const Text(
          'سيتم حذف حسابك وكل بياناتك: الطلبات والعروض والسيارات '
          'والسائقين والتقييمات. لا يمكن التراجع عن ذلك.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            key: const Key('confirmDelete'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(120, 48),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final backend = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    String result;
    try {
      await Push.unregister(backend);
      result = await backend.deleteAccount();
    } catch (_) {
      result = 'error';
    }
    final text = switch (result) {
      'ok' => 'تم حذف الحساب.',
      'trips' => 'لا يمكن حذف الحساب قبل انتهاء الرحلات المحجوزة.',
      'payments' => 'لا يمكن حذف الحساب قبل إتمام المدفوعات المفتوحة.',
      _ => 'تعذر حذف الحساب. حاول مرة أخرى.',
    };
    messenger.showSnackBar(SnackBar(content: Text(text)));
    if (result == 'ok' && context.mounted) await _toWelcome(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      key: const Key('accountMenu'),
      tooltip: 'الحساب',
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (v) => switch (v) {
        'out' => _signOut(context),
        'privacy' => launchUrl(
          Uri.parse(privacyUrl),
          mode: LaunchMode.externalApplication,
        ),
        _ => _delete(context),
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'out', child: Text('تسجيل الخروج')),
        PopupMenuItem(value: 'privacy', child: Text('سياسة الخصوصية')),
        PopupMenuItem(value: 'delete', child: Text('حذف الحساب')),
      ],
    );
  }
}
