import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'customer_home_screen.dart';
import 'provider_home_screen.dart';

/// Erster Bildschirm: Wer bist du?
/// Zwei große Knöpfe, sonst nichts. Die Anmeldung mit Handynummer
/// kommt in Etappe 2 davor.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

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
              Icon(
                Icons.directions_bus_filled,
                size: 72,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'سياحة',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'حجز النقل السياحي بأسعار ثابتة',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              const Spacer(),
              FilledButton.icon(
                key: const Key('customerButton'),
                icon: const Icon(Icons.business_center),
                label: const Text('أنا شركة سياحة'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CustomerHomeScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('providerButton'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.sand,
                  foregroundColor: AppColors.primary,
                ),
                icon: const Icon(Icons.local_shipping),
                label: const Text('أنا مقدم خدمة نقل'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProviderHomeScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
