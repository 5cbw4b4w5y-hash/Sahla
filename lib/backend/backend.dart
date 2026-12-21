import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/city.dart';
import '../data/service_kind.dart';
import '../data/vehicle_type.dart';
import '../models/admin_data.dart';
import '../models/app_user.dart';
import '../models/chauffeur.dart';
import '../models/offer.dart';
import '../models/payment.dart';
import '../models/trip_contact.dart';
import '../models/trip_position.dart';
import '../models/trip_request.dart';
import '../models/vehicle.dart';

/// Alles, was die App von der Datenbank braucht.
/// Zum Ausprobieren gibt es [MemoryBackend] (Daten nur im Handy),
/// später kommt eine Supabase-Version mit denselben Funktionen.
abstract class Backend extends ChangeNotifier {
  AppUser? get currentUser;

  final _notices = StreamController<String>.broadcast();

  /// Kurze Hinweise, wenn bei anderen etwas passiert, das mich betrifft:
  /// neues Angebot, neue Anfrage, Angebot angenommen.
  Stream<String> get notices => _notices.stream;

  @protected
  void notice(String text) {
    if (!_notices.isClosed) _notices.add(text);
    notifyListeners();
  }

  @override
  void dispose() {
    _notices.close();
    super.dispose();
  }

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

  /// Wieder anmelden nur mit der Nummer. Null, wenn die Nummer unbekannt ist.
  Future<AppUser?> signInWithPhone(String phone);

  Future<void> signOut();

  /// Persönliche PIN aktiv (Übergang bis zum WhatsApp-Code).
  bool get pinsActive;

  /// Hat diese Nummer schon eine PIN?
  Future<bool> hasPin(String phone);

  /// PIN prüfen. Ergebnis: ok, wrong, locked oder none.
  Future<String> verifyPin(String phone, String pin);

  /// Eigene PIN setzen (4 Ziffern).
  Future<bool> setMyPin(String pin);

  /// Verwaltung freischalten (PIN). Nötig vor Anmeldung als Verwaltung.
  Future<bool> adminUnlock(String pin);

  /// Muss die Nummer per WhatsApp-Code bestätigt werden?
  Future<bool> codeRequired();

  /// Code an die Nummer schicken. Ergebnis: sent, wait (zu schnell
  /// hintereinander), limit (zu viele) oder phone (ungültige Nummer).
  Future<String> requestCode(String phone);

  /// Code prüfen; true bestätigt die Nummer für diese Anmeldung.
  Future<bool> verifyCode(String phone, String code);

  /// Gerät für Push-Benachrichtigungen beim angemeldeten Nutzer eintragen.
  Future<void> registerPushToken(String token);

  /// Gerät austragen (beim Abmelden).
  Future<void> removePushToken(String token);

  /// Konto mit allen Daten löschen. Ergebnis: ok, trips (gebuchte Fahrt
  /// steht bevor) oder payments (Zahlung noch nicht abgeschlossen).
  Future<String> deleteAccount();

  // Fahrzeuge
  Future<List<Vehicle>> myVehicles();
  Future<void> addVehicle({
    required VehicleType type,
    required String model,
    required String plate,
    required int year,
    required DateTime licenseExpires,
    Uint8List? licensePhoto,
    String color = '',
    String ownerName = '',
    int? seats,
    String chassisNo = '',
    List<Uint8List> photos = const [],
  });

  /// Fotos eines Fahrzeugs ersetzen (Reihenfolge wie VehiclePhotoSlot).
  Future<void> setVehiclePhotos(String vehicleId, List<Uint8List> photos);

  /// Ein Fahrzeugfoto laden (für Anbieter, Agentur, Verwaltung).
  Future<Uint8List?> vehiclePhoto(String path);

  /// Neue Lizenz mit Foto eintragen: Fahrzeug geht zurück in die Prüfung.
  Future<void> renewLicense(
    String vehicleId,
    DateTime licenseExpires, {
    Uint8List? licensePhoto,
  });

  /// Foto der Lizenz laden (Fahrer selbst oder Verwaltung).
  Future<Uint8List?> licensePhotoOf(Vehicle vehicle);

  // Verwaltung
  Future<List<Vehicle>> vehiclesToReview();

  /// Verwaltung: alle Fahrzeuge.
  Future<List<Vehicle>> allVehicles();

  /// Verwaltung: Ablaufdatum ändern, ohne neue Prüfung (z. B. zum Testen
  /// der Sperre das Datum auf gestern setzen).
  Future<void> setLicenseExpiry(String vehicleId, DateTime date);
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
    required VehicleType? vehicleType,
    ServiceKind service = ServiceKind.transport,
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
    required String chauffeurId,
    required int driverPrice,
  });
  Future<List<Offer>> myOffers();
  Future<TripRequest?> requestById(String id);

  /// Anbieter: nach der Buchung anderes Fahrzeug oder anderen Fahrer
  /// einsetzen. Nur bis zum Start der Fahrt, nur gleiche oder größere
  /// Klasse, Lizenz und Führerschein am Fahrttag gültig. [reason] ist Pflicht.
  Future<void> changeOffer(
    String requestId, {
    String? vehicleId,
    String? chauffeurId,
    required String reason,
  });

  /// Kontakt der gebuchten Fahrt; Telefonnummern erst nach bestätigter
  /// Zahlung. null, wenn die Fahrt nicht gebucht ist.
  Future<TripContact?> tripContact(String requestId);

  // Bewertungen
  /// Sterne, die ich als Agentur für diese Fahrt gegeben habe, sonst null.
  Future<int?> myRatingFor(String requestId);

  /// Gebuchte Fahrt nach der Abholzeit bewerten, 1 bis 5 Sterne, nur einmal.
  Future<void> rateTrip(String requestId, int stars);

  /// Durchschnitt und Anzahl meiner Bewertungen als Fahrer.
  Future<({double? average, int count})> myDriverRating();

  // Bezahlung
  /// Zahlung zu einer gebuchten Fahrt (Agentur, Fahrer oder Verwaltung).
  Future<Payment?> paymentFor(String requestId);

  /// InstaPay-Adresse und Wallet-Nummer für Überweisungen.
  Future<PayInfo> payInfo();

  /// Agentur meldet: Betrag überwiesen.
  Future<void> reportPayment(
    String requestId, {
    required PayMethod method,
    String reference = '',
  });

  /// Agentur meldet ein Problem mit der Fahrt; hält die Auszahlung an.
  Future<void> reportIssue(String requestId, String text);

  /// Verwaltung: gemeldete Zahlungen und noch offene Auszahlungen.
  Future<List<Payment>> openPayments();
  Future<void> confirmPayment(String requestId);
  Future<void> markPaidOut(String requestId);

  // Fahrer (Personen) eines Anbieters
  Future<List<Chauffeur>> myChauffeurs();

  /// Fahrer anlegen; [isSelf]: der Anbieter fährt selbst.
  Future<void> addChauffeur({
    required String name,
    required String phone,
    required LicenseGrade grade,
    required DateTime licenseExpires,
    required Uint8List licensePhoto,
    bool isSelf = false,
  });

  /// Neuer Führerschein: zurück in die Prüfung.
  Future<void> renewChauffeurLicense(
    String chauffeurId, {
    required LicenseGrade grade,
    required DateTime licenseExpires,
    required Uint8List licensePhoto,
  });

  Future<Uint8List?> chauffeurPhotoOf(Chauffeur chauffeur);

  /// Verwaltung
  Future<List<Chauffeur>> chauffeursToReview();
  Future<void> reviewChauffeur(
    String chauffeurId, {
    required bool approve,
    String? reason,
  });

  // Live-Karte
  /// Anbieter: Link für den Fahrer dieser angenommenen Fahrt.
  Future<String> trackingLink(String requestId);

  /// Agentur/Anbieter: letzte Position, null wenn noch kein Link existiert.
  Future<TripPosition?> tripPosition(String requestId);

  /// Fahrer-Ansicht über den Link (ohne Konto): Fahrt zum Code.
  Future<Map<String, dynamic>?> trackInfo(String token);

  /// Position senden; [end] beendet die Fahrt.
  Future<void> trackUpdate(
    String token, {
    double? lat,
    double? lng,
    bool end = false,
  });

  // Backoffice (nur Verwaltung)
  /// Freigabe der Verwaltung auf diesem Gerät noch gültig (30 Tage)?
  Future<bool> adminSessionOk();
  Future<AdminOverview> adminOverview();
  Future<List<AdminTrip>> adminTrips();
  Future<List<AdminUserRow>> adminUsers();

  /// Nummer sperren oder entsperren. Gesperrte Nummern können sich nicht
  /// anmelden und keine Anfragen, Angebote oder Fahrzeuge anlegen.
  Future<void> adminSetBlocked(String phone, bool blocked, {String? reason});

  /// Lizenzen und Führerscheine, die in [days] Tagen ablaufen oder
  /// schon abgelaufen sind.
  Future<List<ExpiringItem>> adminExpiring({int days = 30});
  Future<(List<IssueItem>, List<RatingItem>)> adminFeedback();

  /// Problem erledigt: Auszahlung wieder freigeben.
  Future<void> adminClearIssue(String requestId);
  Future<AdminSettings> adminSettings();
  Future<void> adminSaveSettings({
    required num commissionPercent,
    required String instapay,
    required String wallet,
  });

  /// Alle anderen Geräte der Verwaltung abmelden. Ergebnis: Anzahl.
  Future<int> adminLockOtherDevices();
}
