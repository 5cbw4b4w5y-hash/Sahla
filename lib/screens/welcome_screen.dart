import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_user.dart';
import '../services/update_checker.dart';
import '../theme/app_colors.dart';
import 'sign_in_screen.dart';

/// Erster Bildschirm: Wer bist du?
/// Langes Drücken auf das Logo öffnet den Zugang für die Verwaltung.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, this.updateChecker});

  /// Für Tests austauschbar.
  final UpdateChecker? updateChecker;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  @override
  void initState() {
    super.initState();
    _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    final checker = widget.updateChecker ?? UpdateChecker();
    if (!await checker.isUpdateAvailable() || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تحديث جديد'),
        content: const Text('نسخة أحدث من التطبيق متاحة للتحميل.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('لاحقاً'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(120, 48)),
            onPressed: () {
              Navigator.of(context).pop();
              launchUrl(
                Uri.parse(UpdateChecker.downloadUrl),
                mode: LaunchMode.externalApplication,
              );
            },
            child: const Text('تحميل'),
          ),
        ],
      ),
    );
  }

  void _open(UserRole role) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => SignInScreen(role: role)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              GestureDetector(
                key: const Key('logo'),
                onLongPress: () => _open(UserRole.admin),
                child: Column(
                  children: [
                    Icon(
                      Icons.directions_bus_filled,
                      size: 72,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text('سياحة', style: theme.textTheme.headlineLarge),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'نقل سياحي في مصر',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              const Spacer(),
              FilledButton.icon(
                key: const Key('customerButton'),
                icon: const Icon(Icons.business_center),
                label: const Text('أنا شركة سياحة'),
                onPressed: () => _open(UserRole.customer),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('providerButton'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.sand,
                  foregroundColor: AppColors.primary,
                ),
                icon: const Icon(Icons.local_shipping),
                label: const Text('أنا سائق أو صاحب سيارة'),
                onPressed: () => _open(UserRole.driver),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
