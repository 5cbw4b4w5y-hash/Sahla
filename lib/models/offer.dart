enum OfferStatus { pending, accepted, rejected }

/// Provision von Sherif in Prozent auf den Preis des Fahrers.
/// Wird aus den Einstellungen der Datenbank geladen (Testphase: 0).
int commissionPercent = 12;

/// Preis für den Kunden: Fahrerpreis plus Provision, auf ganze Pfund gerundet.
int customerPriceFor(int driverPrice) =>
    (driverPrice * (100 + commissionPercent) / 100).round();

class Offer {
  const Offer({
    required this.id,
    required this.requestId,
    required this.driverId,
    required this.driverName,
    required this.vehicleId,
    required this.vehicleModel,
    required this.vehicleYear,
    required this.driverPrice,
    required this.status,
    required this.createdAt,
    this.ratingAverage,
    this.ratingCount = 0,
    this.storedCustomerPrice,
    this.chauffeurId,
    this.chauffeurName = '',
    this.chauffeurPhone = '',
    this.chauffeurIsSelf = false,
  });

  /// Wer fährt (vom Anbieter gewählt).
  final String? chauffeurId;
  final String chauffeurName;
  final String chauffeurPhone;
  final bool chauffeurIsSelf;

  /// Endpreis, wie ihn die Datenbank beim Angebot berechnet hat.
  final int? storedCustomerPrice;

  final String id;
  final String requestId;
  final String driverId;
  final String driverName;
  final String vehicleId;
  final String vehicleModel;
  final int vehicleYear;

  /// Preis, den der Fahrer bekommt (EGP).
  final int driverPrice;
  final OfferStatus status;
  final DateTime createdAt;

  /// Durchschnitt der Bewertungen des Fahrers, null wenn noch keine.
  final double? ratingAverage;
  final int ratingCount;

  /// Preis, den die Reiseagentur zahlt (EGP).
  int get customerPrice => storedCustomerPrice ?? customerPriceFor(driverPrice);

  Offer copyWith({OfferStatus? status}) => Offer(
    id: id,
    requestId: requestId,
    driverId: driverId,
    driverName: driverName,
    vehicleId: vehicleId,
    vehicleModel: vehicleModel,
    vehicleYear: vehicleYear,
    driverPrice: driverPrice,
    status: status ?? this.status,
    createdAt: createdAt,
    ratingAverage: ratingAverage,
    ratingCount: ratingCount,
    storedCustomerPrice: storedCustomerPrice,
    chauffeurId: chauffeurId,
    chauffeurName: chauffeurName,
    chauffeurPhone: chauffeurPhone,
    chauffeurIsSelf: chauffeurIsSelf,
  );
}
