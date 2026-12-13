import '../data/city.dart';
import '../data/vehicle_type.dart';

enum RequestStatus { open, booked, cancelled }

/// Anfrage einer Reiseagentur, auf die Fahrer Angebote schicken.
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
  final VehicleType vehicleType;
  final RequestStatus status;
  final DateTime createdAt;
  final String notes;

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
    status: status ?? this.status,
    createdAt: createdAt,
    notes: notes,
  );
}
