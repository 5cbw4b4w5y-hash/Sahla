import 'package:material_ui/material_ui.dart';

/// Fahrzeugklassen. `maxPassengers` ist die Praxis-Grenze, die Sherif
/// festgelegt hat (Gepäck und Bequemlichkeit), nicht die Sitzzahl.
enum VehicleType {
  limousine(
    nameAr: 'ليموزين',
    maxPassengers: 2,
    icon: Icons.directions_car,
    models: [
      'هيونداي إلنترا',
      'تويوتا كورولا',
      'كيا سيراتو',
      'سكودا أوكتافيا',
      'مرسيدس إي كلاس',
    ],
  ),
  familyVan(
    nameAr: 'فان عائلي',
    maxPassengers: 6,
    icon: Icons.airport_shuttle,
    models: [
      'ميتسوبيشي إكسباندر',
      'هيونداي اتش وان',
      'كيا كرنفال',
      'مرسيدس فيتو',
    ],
  ),
  van16(
    nameAr: 'ميكروباص',
    maxPassengers: 8,
    icon: Icons.airport_shuttle,
    models: ['تويوتا هايس', 'مرسيدس سبرينتر'],
  ),
  minibus(
    nameAr: 'ميني باص',
    maxPassengers: 28,
    icon: Icons.directions_bus_filled,
    models: ['تويوتا كوستر', 'ميتسوبيشي روزا', 'شيفروليه ميني باص'],
  ),
  bus(
    nameAr: 'أتوبيس كبير',
    maxPassengers: 50,
    icon: Icons.directions_bus,
    models: ['مرسيدس', 'كينج لونج', 'هيجر', 'يوتونج'],
  );

  const VehicleType({
    required this.nameAr,
    required this.maxPassengers,
    required this.icon,
    required this.models,
  });

  final String nameAr;
  final int maxPassengers;
  final IconData icon;

  /// Übliche Modelle in Ägypten, zur Auswahl beim Eintragen.
  final List<String> models;

  /// Kleinstes Fahrzeug, in das die Gruppe passt.
  /// Liefert `null`, wenn die Gruppe für einen Bus zu groß ist.
  static VehicleType? suggestFor(int passengers) {
    for (final type in VehicleType.values) {
      if (passengers <= type.maxPassengers) return type;
    }
    return null;
  }

  static VehicleType fromName(String name) =>
      VehicleType.values.firstWhere((t) => t.name == name);
}
