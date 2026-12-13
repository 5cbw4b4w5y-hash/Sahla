import 'package:material_ui/material_ui.dart';

import '../data/city.dart';
import '../data/vehicle_type.dart';
import '../widgets/coming_soon_note.dart';

/// Startseite für Tour Operator.
/// Zeigt schon die Städte und Fahrzeugarten. Das eigentliche Buchen
/// (Strecke, Datum, Festpreis) bauen wir in Etappe 2.
class CustomerHomeScreen extends StatelessWidget {
  const CustomerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('حجز رحلة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('المدينة', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final city in City.values)
                ChoiceChip(
                  label: Text(
                    city.isActive ? city.nameAr : '${city.nameAr} (قريباً)',
                  ),
                  selected: city == City.luxor,
                  onSelected: city.isActive ? (_) {} : null,
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text('نوع السيارة', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final type in VehicleType.values)
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                leading: Icon(
                  type.icon,
                  size: 40,
                  color: theme.colorScheme.primary,
                ),
                title: Text(type.nameAr, style: theme.textTheme.titleLarge),
                subtitle: Text('حتى ${type.maxPassengers} راكب'),
              ),
            ),
          const SizedBox(height: 16),
          const ComingSoonNote(text: 'طلب العروض من السائقين قريباً'),
        ],
      ),
    );
  }
}
