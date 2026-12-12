import 'package:material_ui/material_ui.dart';

/// Die vier Fahrzeugarten, die über die App gebucht werden.
/// `maxPassengers` ist ein Richtwert, den wir mit den Anbietern
/// in Luxor noch bestätigen.
enum VehicleType {
  limousine(nameAr: 'ليموزين', maxPassengers: 3, icon: Icons.directions_car),
  van16(nameAr: 'ميكروباص', maxPassengers: 16, icon: Icons.airport_shuttle),
  minibus(
    nameAr: 'ميني باص',
    maxPassengers: 28,
    icon: Icons.directions_bus_filled,
  ),
  bus(nameAr: 'أتوبيس كبير', maxPassengers: 50, icon: Icons.directions_bus);

  const VehicleType({
    required this.nameAr,
    required this.maxPassengers,
    required this.icon,
  });

  final String nameAr;
  final int maxPassengers;
  final IconData icon;

  /// Kleinstes Fahrzeug, in das die Gruppe passt.
  /// Liefert `null`, wenn die Gruppe für einen Bus zu groß ist.
  static VehicleType? suggestFor(int passengers) {
    for (final type in VehicleType.values) {
      if (passengers <= type.maxPassengers) return type;
    }
    return null;
  }
}
