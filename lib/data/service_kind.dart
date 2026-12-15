import 'package:material_ui/material_ui.dart';

/// Dienstarten. Heute ist nur Transport aktiv; weitere Dienste wie
/// Reiseführer kommen ohne Umbau der Buchung dazu (Sherif 15.12.2026).
/// Der Name muss dem Datenbank-Typ service_kind entsprechen.
enum ServiceKind {
  transport(nameAr: 'نقل سياحي', icon: Icons.directions_bus, active: true),
  guide(nameAr: 'مرشد سياحي', icon: Icons.tour, active: false);

  const ServiceKind({
    required this.nameAr,
    required this.icon,
    required this.active,
  });

  final String nameAr;
  final IconData icon;

  /// In der App schon buchbar.
  final bool active;

  /// Braucht Fahrzeug, Fahrzeugklasse und Führerschein.
  bool get needsVehicle => this == transport;

  static ServiceKind fromName(String? name) => ServiceKind.values.firstWhere(
    (s) => s.name == name,
    orElse: () => transport,
  );
}
