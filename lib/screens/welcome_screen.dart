import 'package:material_ui/material_ui.dart';

import '../models/app_user.dart';
import '../theme/app_colors.dart';
import 'phone_login_screen.dart';
import 'sign_in_screen.dart';

/// Erster Bildschirm: Wer bist du?
/// Langes Drücken auf das Logo öffnet den Zugang für die Verwaltung.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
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
              const SizedBox(height: 8),
              TextButton(
                key: const Key('haveAccount'),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  textStyle: const TextStyle(fontSize: 18),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PhoneLoginScreen(),
                  ),
                ),
                child: const Text('لدي حساب: دخول برقم الموبايل'),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
