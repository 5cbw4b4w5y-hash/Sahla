import '../data/vehicle_type.dart';

/// Prüfstatus durch das App-Team.
enum ReviewStatus { pending, approved, rejected }

/// Was der Fahrer sieht: Prüfstatus plus Sperre bei abgelaufener Lizenz.
enum VehicleState { pending, approved, rejected, frozen }

class Vehicle {
  const Vehicle({
    required this.id,
    required this.driverId,
    required this.type,
    required this.model,
    required this.plate,
    required this.year,
    required this.licenseExpires,
    required this.review,
    this.rejectReason,
    this.licensePhoto,
  });

  final String id;
  final String driverId;
  final VehicleType type;
  final String model;
  final String plate;
  final int year;

  /// Ablaufdatum der Fahrzeuglizenz (رخصة السيارة).
  final DateTime licenseExpires;
  final ReviewStatus review;
  final String? rejectReason;

  /// Pfad des Lizenzfotos im Speicher, null wenn keins.
  final String? licensePhoto;

  /// Lizenz gilt bis einschließlich Ablaufdatum.
  bool isLicenseValid(DateTime today) {
    final day = DateTime(today.year, today.month, today.day);
    return !licenseExpires.isBefore(day);
  }

  /// Gesperrt, sobald die Lizenz abgelaufen ist, egal ob vorher freigegeben.
  VehicleState stateOn(DateTime today) {
    if (review == ReviewStatus.rejected) return VehicleState.rejected;
    if (!isLicenseValid(today)) return VehicleState.frozen;
    if (review == ReviewStatus.pending) return VehicleState.pending;
    return VehicleState.approved;
  }

  bool canWork(DateTime today) => stateOn(today) == VehicleState.approved;

  Vehicle copyWith({
    DateTime? licenseExpires,
    ReviewStatus? review,
    String? rejectReason,
    String? licensePhoto,
  }) {
    return Vehicle(
      id: id,
      driverId: driverId,
      type: type,
      model: model,
      plate: plate,
      year: year,
      licenseExpires: licenseExpires ?? this.licenseExpires,
      review: review ?? this.review,
      rejectReason: rejectReason,
      licensePhoto: licensePhoto ?? this.licensePhoto,
    );
  }
}
