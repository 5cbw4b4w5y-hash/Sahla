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
    this.color = '',
    this.ownerName = '',
    this.seats,
    this.chassisNo = '',
    this.photos = const [],
  });

  /// Fotos des Fahrzeugs (Pfade im Speicher), Reihenfolge wie [VehiclePhotoSlot].
  final List<String> photos;

  /// Farbe, damit Agentur und Gäste das Fahrzeug vor Ort erkennen.
  final String color;

  /// Halter laut Lizenz (اسم المالك), meist die Transportfirma.
  final String ownerName;

  /// Sitzplätze laut Lizenz (freiwillig).
  final int? seats;

  /// Fahrgestellnummer (رقم الشاسيه, freiwillig).
  final String chassisNo;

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
    List<String>? photos,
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
      color: color,
      ownerName: ownerName,
      seats: seats,
      chassisNo: chassisNo,
      photos: photos ?? this.photos,
    );
  }
}

/// Anleitung für die Fahrzeugfotos. Die ersten vier sind Pflicht.
enum VehiclePhotoSlot {
  frontAngle(
    'من الأمام بزاوية',
    'قف على بعد ثلاث خطوات من الركن الأمامي. تظهر الواجهة والجانب كاملين.',
  ),
  rearAngle(
    'من الخلف بزاوية',
    'من الركن الخلفي المقابل. تظهر الخلفية والجانب الآخر كاملين.',
  ),
  frontInside(
    'من الداخل: الأمام',
    'افتح الباب وصوّر مقعد السائق ولوحة القيادة.',
  ),
  passengerInside(
    'من الداخل: مقاعد الركاب',
    'صوّر كل مقاعد الركاب من الباب الخلفي أو من مقدمة الصالون.',
  ),
  luggage(
    'مكان الحقائب (اختياري)',
    'افتح الشنطة أو مكان الحقائب وصوّره فارغا.',
    required: false,
  );

  const VehiclePhotoSlot(this.titleAr, this.hintAr, {this.required = true});
  final String titleAr;
  final String hintAr;
  final bool required;

  static int get requiredCount => values.where((s) => s.required).length;
}

/// Allgemeine Hinweise vor dem Fotografieren.
const vehiclePhotoTipsAr = [
  'صوّر في النهار وفي مكان مفتوح.',
  'السيارة نظيفة من الخارج والداخل.',
  'بدون أشخاص في الصورة.',
  'امسك الهاتف بالعرض.',
];
