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
  });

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
  );
}

/// Wohin die Agentur überweist. Leer, solange nicht eingetragen.
class PayInfo {
  const PayInfo({this.instapay, this.wallet});

  final String? instapay;
  final String? wallet;

  bool get isEmpty => (instapay ?? '').isEmpty && (wallet ?? '').isEmpty;
}
