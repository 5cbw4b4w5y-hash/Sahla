import '../data/vehicle_type.dart';
import 'vehicle.dart';

/// Stufe des ägyptischen Führerscheins.
/// Personenbeförderung braucht einen Berufsführerschein (رخصة مهنية):
/// 3. Stufe Taxi, Mikrobus, Busse bis 17 Fahrgäste; 2. Stufe Busse bis
/// 26 Fahrgäste; 1. Stufe alle Fahrzeuge (contactcars.com, 14.12.2026).
enum LicenseGrade {
  private('رخصة خاصة', 0),
  third('مهنية درجة ثالثة', 1),
  second('مهنية درجة ثانية', 2),
  first('مهنية درجة أولى', 3);

  const LicenseGrade(this.nameAr, this.level);
  final String nameAr;
  final int level;

  static LicenseGrade fromName(String name) =>
      values.firstWhere((g) => g.name == name, orElse: () => private);

  /// Mindeststufe je Fahrzeugklasse.
  static LicenseGrade requiredFor(VehicleType type) => switch (type) {
    VehicleType.limousine ||
    VehicleType.familyVan ||
    VehicleType.van16 => third,
    VehicleType.minibus => second,
    VehicleType.bus => first,
  };

  bool allows(VehicleType type) => level >= requiredFor(type).level;
}

/// Person, die eine Fahrt fährt. Ein Anbieter legt seine Fahrer einmal an;
/// er kann auch selbst fahren ([isSelf]).
class Chauffeur {
  const Chauffeur({
    required this.id,
    required this.providerId,
    required this.name,
    required this.phone,
    required this.grade,
    required this.licenseExpires,
    required this.review,
    this.isSelf = false,
    this.licensePhoto,
    this.rejectReason,
  });

  final String id;
  final String providerId;
  final String name;
  final String phone;
  final LicenseGrade grade;
  final DateTime licenseExpires;
  final ReviewStatus review;
  final bool isSelf;
  final String? licensePhoto;
  final String? rejectReason;

  bool isLicenseValid(DateTime today) {
    final day = DateTime(today.year, today.month, today.day);
    return !licenseExpires.isBefore(day);
  }

  /// Gleiche Logik wie beim Fahrzeug: abgelaufen = gesperrt.
  VehicleState stateOn(DateTime today) {
    if (review == ReviewStatus.rejected) return VehicleState.rejected;
    if (!isLicenseValid(today)) return VehicleState.frozen;
    if (review == ReviewStatus.pending) return VehicleState.pending;
    return VehicleState.approved;
  }

  /// Darf diese Fahrzeugklasse heute fahren.
  bool canDrive(VehicleType type, DateTime today) =>
      stateOn(today) == VehicleState.approved && grade.allows(type);

  Chauffeur copyWith({
    LicenseGrade? grade,
    DateTime? licenseExpires,
    ReviewStatus? review,
    String? licensePhoto,
    String? rejectReason,
  }) => Chauffeur(
    id: id,
    providerId: providerId,
    name: name,
    phone: phone,
    grade: grade ?? this.grade,
    licenseExpires: licenseExpires ?? this.licenseExpires,
    review: review ?? this.review,
    isSelf: isSelf,
    licensePhoto: licensePhoto ?? this.licensePhoto,
    rejectReason: rejectReason,
  );
}
