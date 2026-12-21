/// Kontakt einer gebuchten Fahrt. Telefonnummern gibt es erst, wenn die
/// Zahlung der Agentur bestätigt ist ([paid]).
class TripContact {
  const TripContact({
    required this.paid,
    this.chauffeurName = '',
    this.chauffeurPhone = '',
    this.providerName = '',
    this.providerPhone = '',
    this.vehicleModel = '',
    this.vehicleYear,
    this.plate = '',
    this.customerName = '',
    this.customerPhone = '',
    this.lastChangeReason,
    this.lastChangeAt,
  });

  final bool paid;

  /// Für die Agentur: wer fährt, mit welchem Fahrzeug, welcher Anbieter.
  final String chauffeurName;
  final String chauffeurPhone;
  final String providerName;
  final String providerPhone;
  final String vehicleModel;
  final int? vehicleYear;
  final String plate;

  /// Für den Anbieter: die Agentur.
  final String customerName;
  final String customerPhone;

  /// Letzter Tausch von Fahrzeug oder Fahrer, null wenn keiner.
  final String? lastChangeReason;
  final DateTime? lastChangeAt;

  factory TripContact.fromJson(Map<String, dynamic> j) {
    final change = j['last_change'] as Map<String, dynamic>?;
    return TripContact(
      paid: j['paid'] == true,
      chauffeurName: j['chauffeur_name'] as String? ?? '',
      chauffeurPhone: j['chauffeur_phone'] as String? ?? '',
      providerName: j['provider_name'] as String? ?? '',
      providerPhone: j['provider_phone'] as String? ?? '',
      vehicleModel: j['vehicle_model'] as String? ?? '',
      vehicleYear: j['vehicle_year'] as int?,
      plate: j['plate'] as String? ?? '',
      customerName: j['customer_name'] as String? ?? '',
      customerPhone: j['customer_phone'] as String? ?? '',
      lastChangeReason: change?['reason'] as String?,
      lastChangeAt: change?['at'] == null
          ? null
          : DateTime.parse(change!['at'] as String).toLocal(),
    );
  }
}
