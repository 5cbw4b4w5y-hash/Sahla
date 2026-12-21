/// Zahlung zu einer gebuchten Fahrt.
/// Testphase: Agentur überweist per InstaPay oder Wallet und meldet es,
/// die Verwaltung bestätigt den Eingang und zahlt den Fahrer aus.
enum PaymentStatus { due, reported, confirmed }

enum PayMethod {
  instapay('إنستاباي'),
  wallet('محفظة موبايل');

  const PayMethod(this.label);
  final String label;

  static PayMethod? fromName(String? name) {
    for (final m in values) {
      if (m.name == name) return m;
    }
    return null;
  }
}

class Payment {
  const Payment({
    required this.requestId,
    required this.customerId,
    required this.driverId,
    required this.amount,
    required this.driverAmount,
    required this.status,
    this.method,
    this.reference,
    this.paidOut = false,
    this.customerName = '',
    this.driverName = '',
    this.driverPhone = '',
    this.pickupAt,
    this.issue,
    this.tripStartedAt,
    this.tripEndedAt,
    this.routePoints = 0,
  });

  /// Problem, das die Agentur gemeldet hat; hält die Auszahlung an.
  final String? issue;

  /// Nachweis der Fahrt über den Link des Fahrers.
  final DateTime? tripStartedAt;
  final DateTime? tripEndedAt;
  final int routePoints;

  /// Wartezeit nach dem Ende, in der die Agentur ein Problem melden kann.
  static const holdTime = Duration(hours: 24);

  /// Ab wann die Auszahlung frei ist (Ende + 24 Stunden).
  DateTime? get releaseAt => tripEndedAt?.add(holdTime);

  /// Frei zur Auszahlung: bestätigt, Fahrt beendet, 24 Stunden vorbei,
  /// kein Problem gemeldet.
  bool readyForPayout(DateTime now) =>
      status == PaymentStatus.confirmed &&
      !paidOut &&
      issue == null &&
      releaseAt != null &&
      !releaseAt!.isAfter(now);

  /// Agentur darf bis 24 Stunden nach dem Ende ein Problem melden.
  bool canReportIssue(DateTime now) =>
      !paidOut &&
      issue == null &&
      (releaseAt == null || now.isBefore(releaseAt!));

  final String requestId;
  final String customerId;
  final String driverId;

  /// Zahlt die Agentur (mit Provision), EGP.
  final int amount;

  /// Bekommt der Fahrer, EGP.
  final int driverAmount;
  final PaymentStatus status;
  final PayMethod? method;
  final String? reference;

  /// Fahrer wurde ausgezahlt.
  final bool paidOut;

  // Nur für die Verwaltung.
  final String customerName;
  final String driverName;
  final String driverPhone;

  /// Abholzeit der Fahrt; Auszahlung an den Fahrer erst danach.
  final DateTime? pickupAt;

  int get commission => amount - driverAmount;

  Payment copyWith({
    PaymentStatus? status,
    PayMethod? method,
    String? reference,
    bool? paidOut,
    String? issue,
    bool clearIssue = false,
    DateTime? tripStartedAt,
    DateTime? tripEndedAt,
    int? routePoints,
  }) => Payment(
    requestId: requestId,
    customerId: customerId,
    driverId: driverId,
    amount: amount,
    driverAmount: driverAmount,
    status: status ?? this.status,
    method: method ?? this.method,
    reference: reference ?? this.reference,
    paidOut: paidOut ?? this.paidOut,
    customerName: customerName,
    driverName: driverName,
    driverPhone: driverPhone,
    pickupAt: pickupAt,
    issue: clearIssue ? null : issue ?? this.issue,
    tripStartedAt: tripStartedAt ?? this.tripStartedAt,
    tripEndedAt: tripEndedAt ?? this.tripEndedAt,
    routePoints: routePoints ?? this.routePoints,
  );
}

/// Wohin die Agentur überweist. Leer, solange nicht eingetragen.
class PayInfo {
  const PayInfo({this.instapay, this.wallet});

  final String? instapay;
  final String? wallet;

  bool get isEmpty => (instapay ?? '').isEmpty && (wallet ?? '').isEmpty;
}
