import 'package:flutter/foundation.dart';

import '../data/city.dart';
import '../data/vehicle_type.dart';
import '../models/app_user.dart';
import '../models/offer.dart';
import '../models/trip_request.dart';
import '../models/vehicle.dart';

/// Alles, was die App von der Datenbank braucht.
/// Zum Ausprobieren gibt es [MemoryBackend] (Daten nur im Handy),
/// später kommt eine Supabase-Version mit denselben Funktionen.
abstract class Backend extends ChangeNotifier {
  AppUser? get currentUser;

  /// Heutiges Datum; in Tests austauschbar.
  DateTime today();

  Future<AppUser> signIn({
    required UserRole role,
    required String name,
    required String phone,
    String? companyName,

    /// Nur Fahrer: ägyptische Personalausweisnummer (الرقم القومي).
    /// Wird getrennt gespeichert und nur von Fahrer und Verwaltung gelesen.
    String? nationalId,
  });

  Future<void> signOut();

  // Fahrzeuge
  Future<List<Vehicle>> myVehicles();
  Future<void> addVehicle({
    required VehicleType type,
    required String model,
    required String plate,
    required int year,
    required DateTime licenseExpires,
  });

  /// Neue Lizenz eintragen: Fahrzeug geht zurück in die Prüfung.
  Future<void> renewLicense(String vehicleId, DateTime licenseExpires);

  // Verwaltung
  Future<List<Vehicle>> vehiclesToReview();
  Future<String> driverName(String driverId);
  Future<void> reviewVehicle(
    String vehicleId, {
    required bool approve,
    String? reason,
  });

  // Anfragen (Kunde)
  Future<void> createRequest({
    required City city,
    required String from,
    required String to,
    required DateTime pickupAt,
    required int passengers,
    required VehicleType vehicleType,
    String notes,
  });
  Future<List<TripRequest>> myRequests();
  Future<List<Offer>> offersFor(String requestId);
  Future<void> acceptOffer(String offerId);

  // Anfragen (Fahrer)
  /// Offene Anfragen, für die der Fahrer ein passendes, gültiges Fahrzeug hat.
  Future<List<TripRequest>> openRequestsForDriver();
  Future<void> sendOffer({
    required String requestId,
    required String vehicleId,
    required int driverPrice,
  });
  Future<List<Offer>> myOffers();
  Future<TripRequest?> requestById(String id);
}
