import '../data/city.dart';
import '../data/service_kind.dart';
import '../data/vehicle_type.dart';

enum RequestStatus { open, booked, cancelled }

/// Anfrage einer Reiseagentur, auf die Anbieter Angebote schicken.
/// [vehicleType] gibt es nur beim Dienst Transport.
class TripRequest {
  const TripRequest({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.city,
    required this.from,
    required this.to,
    required this.pickupAt,
    required this.passengers,
    required this.vehicleType,
    this.service = ServiceKind.transport,
    required this.status,
    required this.createdAt,
    this.notes = '',
  });

  final String id;
  final String customerId;
  final String customerName;
  final City city;
  final String from;
  final String to;
  final DateTime pickupAt;
  final int passengers;
  final VehicleType? vehicleType;
  final ServiceKind service;
  final RequestStatus status;
  final DateTime createdAt;
  final String notes;

  /// Kurzbeschreibung: Fahrzeugklasse beim Transport, sonst der Dienst.
  String get kindAr => vehicleType?.nameAr ?? service.nameAr;

  TripRequest copyWith({RequestStatus? status}) => TripRequest(
    id: id,
    customerId: customerId,
    customerName: customerName,
    city: city,
    from: from,
    to: to,
    pickupAt: pickupAt,
    passengers: passengers,
    vehicleType: vehicleType,
    service: service,
    status: status ?? this.status,
    createdAt: createdAt,
    notes: notes,
  );
}
