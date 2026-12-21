import 'dart:typed_data';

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
import 'backend.dart';

/// Daten nur im Speicher des Handys, mit Beispieldaten zum Ausprobieren.
/// Nach dem Schließen der App ist alles wieder wie am Anfang.
class MemoryBackend extends Backend {
  MemoryBackend({DateTime Function()? clock, bool withDemoData = true})
    : _clock = clock ?? DateTime.now {
    if (withDemoData) _seed();
  }

  final DateTime Function() _clock;
  AppUser? _user;
  int _nextId = 1;

  final _users = <String, AppUser>{};
  final _vehicles = <Vehicle>[];
  final _requests = <TripRequest>[];
  final _offers = <Offer>[];

  /// Bewertungen je Fahrer (Sterne 1 bis 5).
  final _ratings = <String, List<int>>{};

  final _payments = <String, Payment>{};

  /// Beispiel-Zahlungsdaten.
  PayInfo payInfoValue = const PayInfo(
    instapay: 'https://ipn.eg/S/example/instapay/demo',
    wallet: '01000000000',
  );

  /// Bewertung je Anfrage (Sterne).
  final _tripRatings = <String, int>{};

  String _id() => 'm${_nextId++}';

  @override
  AppUser? get currentUser => _user;

  @override
  DateTime today() => _clock();

  AppUser get _me {
    final user = _user;
    if (user == null) throw StateError('Nicht angemeldet');
    return user;
  }

  @override
  Future<AppUser> signIn({
    required UserRole role,
    required String name,
    required String phone,
    String? companyName,
    String? nationalId,
  }) async {
    if (role != UserRole.admin && blockedPhones.containsKey(phone)) {
      throw StateError('blocked');
    }
    final existing = _users.values.where(
      (u) => u.phone == phone && u.role == role,
    );
    _user = existing.isNotEmpty
        ? existing.first
        : AppUser(
            id: _id(),
            role: role,
            name: name,
            phone: phone,
            companyName: companyName,
          );
    _users[_user!.id] = _user!;
    if (role == UserRole.customer) _adoptDemoRequests(_user!);
    notifyListeners();
    return _user!;
  }

  /// Zum Ausprobieren: Die erste Reiseagentur, die sich anmeldet,
  /// übernimmt die Beispiel-Anfrage mit ihren Angeboten.
  void _adoptDemoRequests(AppUser user) {
    for (var i = 0; i < _requests.length; i++) {
      final r = _requests[i];
      if (r.customerId != 'demo-agency') continue;
      _requests[i] = TripRequest(
        id: r.id,
        customerId: user.id,
        customerName: user.displayName,
        city: r.city,
        from: r.from,
        to: r.to,
        pickupAt: r.pickupAt,
        passengers: r.passengers,
        vehicleType: r.vehicleType,
        service: r.service,
        status: r.status,
        createdAt: r.createdAt,
        notes: r.notes,
      );
    }
  }

  @override
  Future<AppUser?> signInWithPhone(String phone) async {
    if (blockedPhones.containsKey(phone)) throw StateError('blocked');
    final found = _users.values.where((u) => u.phone == phone).toList();
    if (found.isEmpty) return null;
    _user = found.last;
    notifyListeners();
    return _user;
  }

  @override
  Future<void> signOut() async {
    _user = null;
    notifyListeners();
  }

  /// Für Tests: persönliche PINs je Nummer.
  @override
  bool pinsActive = false;
  final Map<String, String> pins = {};

  @override
  Future<bool> hasPin(String phone) async => pins.containsKey(phone);

  @override
  Future<String> verifyPin(String phone, String pin) async {
    final p = pins[phone];
    if (p == null) return 'none';
    return p == pin ? 'ok' : 'wrong';
  }

  @override
  Future<bool> setMyPin(String pin) async {
    pins[_me.phone] = pin;
    return true;
  }

  /// Für Tests: Verwaltungs-PIN.
  String adminPin = '123456';

  @override
  Future<bool> adminUnlock(String pin) async => pin == adminPin;

  /// Für Tests: Code-Pflicht an, Code ist immer 123456.
  bool requireCode = false;

  @override
  Future<bool> codeRequired() async => requireCode;

  @override
  Future<String> requestCode(String phone) async => 'sent';

  @override
  Future<bool> verifyCode(String phone, String code) async => code == '123456';

  /// Geräte je Nutzer (nur für Tests sichtbar).
  final Map<String, String> pushTokens = {};

  @override
  Future<void> registerPushToken(String token) async =>
      pushTokens[token] = _me.id;

  @override
  Future<void> removePushToken(String token) async => pushTokens.remove(token);

  @override
  Future<String> deleteAccount() async {
    final me = _me;
    final now = _clock();
    final busy = _requests.any(
      (r) =>
          r.status == RequestStatus.booked &&
          r.pickupAt.isAfter(now) &&
          (r.customerId == me.id ||
              _offers.any(
                (o) =>
                    o.requestId == r.id &&
                    o.driverId == me.id &&
                    o.status == OfferStatus.accepted,
              )),
    );
    if (busy) return 'trips';
    _vehicles.removeWhere((v) => v.driverId == me.id);
    _requests.removeWhere((r) => r.customerId == me.id);
    _offers.removeWhere((o) => o.driverId == me.id);
    _users.remove(me.id);
    pushTokens.removeWhere((_, id) => id == me.id);
    _user = null;
    notifyListeners();
    return 'ok';
  }

  @override
  Future<List<Vehicle>> myVehicles() async =>
      _vehicles.where((v) => v.driverId == _me.id).toList();

  @override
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
  }) async {
    final id = _id();
    if (licensePhoto != null) _photos[id] = licensePhoto;
    final paths = [for (var i = 0; i < photos.length; i++) 'mem/$id/car-$i'];
    for (var i = 0; i < photos.length; i++) {
      _photos[paths[i]] = photos[i];
    }
    _vehicles.add(
      Vehicle(
        id: id,
        driverId: _me.id,
        licensePhoto: licensePhoto == null ? null : 'mem/$id',
        type: type,
        model: model,
        plate: plate,
        year: year,
        licenseExpires: licenseExpires,
        review: ReviewStatus.pending,
        color: color,
        ownerName: ownerName,
        seats: seats,
        chassisNo: chassisNo,
        photos: paths,
      ),
    );
    notifyListeners();
  }

  @override
  Future<void> setVehiclePhotos(
    String vehicleId,
    List<Uint8List> photos,
  ) async {
    final stamp = _nextId++;
    final paths = [
      for (var i = 0; i < photos.length; i++) 'mem/$vehicleId/car-$stamp-$i',
    ];
    for (var i = 0; i < photos.length; i++) {
      _photos[paths[i]] = photos[i];
    }
    _replaceVehicle(vehicleId, (v) => v.copyWith(photos: paths));
  }

  @override
  Future<Uint8List?> vehiclePhoto(String path) async => _photos[path];

  @override
  Future<void> renewLicense(
    String vehicleId,
    DateTime licenseExpires, {
    Uint8List? licensePhoto,
  }) async {
    if (licensePhoto != null) _photos[vehicleId] = licensePhoto;
    _replaceVehicle(
      vehicleId,
      (v) => v.copyWith(
        licenseExpires: licenseExpires,
        review: ReviewStatus.pending,
        licensePhoto: licensePhoto == null ? null : 'mem/$vehicleId',
      ),
    );
  }

  final _photos = <String, Uint8List>{};

  @override
  Future<Uint8List?> licensePhotoOf(Vehicle vehicle) async =>
      _photos[vehicle.id];

  @override
  Future<List<Vehicle>> allVehicles() async => List.of(_vehicles);

  @override
  Future<void> setLicenseExpiry(String vehicleId, DateTime date) async {
    if (_me.role != UserRole.admin) throw StateError('Nur Verwaltung');
    _replaceVehicle(
      vehicleId,
      (v) => v.copyWith(licenseExpires: date, rejectReason: v.rejectReason),
    );
  }

  @override
  Future<List<Vehicle>> vehiclesToReview() async =>
      _vehicles.where((v) => v.review == ReviewStatus.pending).toList();

  @override
  Future<String> driverName(String driverId) async =>
      _users[driverId]?.name ?? '';

  @override
  Future<void> reviewVehicle(
    String vehicleId, {
    required bool approve,
    String? reason,
  }) async {
    _replaceVehicle(
      vehicleId,
      (v) => v.copyWith(
        review: approve ? ReviewStatus.approved : ReviewStatus.rejected,
        rejectReason: approve ? null : reason,
      ),
    );
  }

  void _replaceVehicle(String id, Vehicle Function(Vehicle) change) {
    final i = _vehicles.indexWhere((v) => v.id == id);
    if (i < 0) return;
    _vehicles[i] = change(_vehicles[i]);
    notifyListeners();
  }

  @override
  Future<void> createRequest({
    required City city,
    required String from,
    required String to,
    required DateTime pickupAt,
    required int passengers,
    required VehicleType? vehicleType,
    ServiceKind service = ServiceKind.transport,
    String notes = '',
  }) async {
    _requests.add(
      TripRequest(
        id: _id(),
        customerId: _me.id,
        customerName: _me.displayName,
        city: city,
        from: from,
        to: to,
        pickupAt: pickupAt,
        passengers: passengers,
        vehicleType: vehicleType,
        service: service,
        status: RequestStatus.open,
        createdAt: _clock(),
        notes: notes,
      ),
    );
    notifyListeners();
  }

  @override
  Future<List<TripRequest>> myRequests() async {
    final list = _requests.where((r) => r.customerId == _me.id).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<List<Offer>> offersFor(String requestId) async {
    final list = _offers.where((o) => o.requestId == requestId).map((o) {
      final v = _vehicles.where((v) => v.id == o.vehicleId).firstOrNull;
      return v == null ? o : o.copyWith(vehiclePhotos: v.photos);
    }).toList();
    list.sort((a, b) => a.driverPrice.compareTo(b.driverPrice));
    return list;
  }

  @override
  Future<void> acceptOffer(String offerId) async {
    final offer = _offers.firstWhere((o) => o.id == offerId);
    for (var i = 0; i < _offers.length; i++) {
      final o = _offers[i];
      if (o.requestId != offer.requestId) continue;
      _offers[i] = o.copyWith(
        status: o.id == offerId ? OfferStatus.accepted : OfferStatus.rejected,
      );
    }
    final r = _requests.indexWhere((r) => r.id == offer.requestId);
    _requests[r] = _requests[r].copyWith(status: RequestStatus.booked);
    _payments[offer.requestId] = Payment(
      requestId: offer.requestId,
      customerId: _requests[r].customerId,
      driverId: offer.driverId,
      amount: offer.customerPrice,
      driverAmount: offer.driverPrice,
      status: PaymentStatus.due,
      customerName: _requests[r].customerName,
      driverName: offer.driverName,
      driverPhone: _users[offer.driverId]?.phone ?? '',
      pickupAt: _requests[r].pickupAt,
    );
    notifyListeners();
  }

  @override
  Future<List<TripRequest>> openRequestsForDriver() async {
    final now = _clock();
    final usable = _vehicles.where(
      (v) => v.driverId == _me.id && v.canWork(now),
    );
    return _requests
        .where(
          (r) =>
              r.status == RequestStatus.open &&
              usable.any((v) => fitsRequest(v, r)) &&
              !_offers.any((o) => o.requestId == r.id && o.driverId == _me.id),
        )
        .toList();
  }

  /// Fahrzeug passt, wenn es die gewünschte Klasse hat.
  static bool fitsRequest(Vehicle v, TripRequest r) => v.type == r.vehicleType;

  @override
  Future<void> sendOffer({
    required String requestId,
    required String vehicleId,
    required String chauffeurId,
    required int driverPrice,
  }) async {
    final vehicle = _vehicles.firstWhere((v) => v.id == vehicleId);
    if (!vehicle.canWork(_clock())) {
      throw StateError('Fahrzeug ist gesperrt oder nicht freigegeben');
    }
    final chauffeur = _chauffeurs.firstWhere((c) => c.id == chauffeurId);
    if (chauffeur.providerId != _me.id ||
        !chauffeur.canDrive(vehicle.type, _clock())) {
      throw StateError('Fahrer darf dieses Fahrzeug nicht fahren');
    }
    final ratings = _ratings[_me.id] ?? const [];
    _offers.add(
      Offer(
        id: _id(),
        requestId: requestId,
        driverId: _me.id,
        driverName: _me.name,
        vehicleId: vehicleId,
        vehicleModel: vehicle.model,
        vehicleYear: vehicle.year,
        driverPrice: driverPrice,
        status: OfferStatus.pending,
        createdAt: _clock(),
        chauffeurId: chauffeur.id,
        chauffeurName: chauffeur.name,
        chauffeurPhone: chauffeur.phone,
        chauffeurIsSelf: chauffeur.isSelf,
        ratingAverage: ratings.isEmpty
            ? null
            : ratings.reduce((a, b) => a + b) / ratings.length,
        ratingCount: ratings.length,
      ),
    );
    notifyListeners();
  }

  /// Verlauf der Tauschs je Anfrage (Grund, Zeit).
  final _changes = <String, List<(String, DateTime)>>{};

  @override
  Future<void> changeOffer(
    String requestId, {
    String? vehicleId,
    String? chauffeurId,
    required String reason,
  }) async {
    final i = _offers.indexWhere(
      (o) =>
          o.requestId == requestId &&
          o.status == OfferStatus.accepted &&
          o.driverId == _me.id,
    );
    final request = _requests.where((r) => r.id == requestId).firstOrNull;
    if (i < 0 || request == null || request.status != RequestStatus.booked) {
      throw StateError('not allowed');
    }
    if (_positions[requestId]?.started ?? false) {
      throw StateError('trip already started');
    }
    if (reason.trim().isEmpty) throw StateError('reason required');
    final old = _offers[i];
    final day = request.pickupAt;
    var next = old;
    if (request.service == ServiceKind.transport) {
      final v = _vehicles.firstWhere((v) => v.id == vehicleId);
      final oldV = _vehicles.where((x) => x.id == old.vehicleId).firstOrNull;
      final wanted = request.vehicleType ?? oldV?.type ?? v.type;
      if (v.driverId != _me.id || !v.canWork(day)) {
        throw StateError('vehicle not allowed');
      }
      if (v.type.index < wanted.index ||
          (oldV != null && v.type.index < oldV.type.index)) {
        throw StateError('downgrade not allowed');
      }
      final c = _chauffeurs.firstWhere((c) => c.id == chauffeurId);
      if (c.providerId != _me.id || !c.canDrive(v.type, day)) {
        throw StateError('chauffeur not allowed for this vehicle');
      }
      next = old.copyWith(
        vehicleId: v.id,
        vehicleModel: v.model,
        vehicleYear: v.year,
        chauffeurId: c.id,
        chauffeurName: c.name,
        chauffeurPhone: c.phone,
        chauffeurIsSelf: c.isSelf,
      );
    }
    _offers[i] = next;
    (_changes[requestId] ??= []).add((reason.trim(), _clock()));
    notifyListeners();
  }

  @override
  Future<TripContact?> tripContact(String requestId) async {
    final o = _offers
        .where(
          (o) => o.requestId == requestId && o.status == OfferStatus.accepted,
        )
        .firstOrNull;
    final r = _requests.where((r) => r.id == requestId).firstOrNull;
    if (o == null || r == null) return null;
    final me = _me.id;
    if (me != o.driverId && me != r.customerId && _me.role != UserRole.admin) {
      return null;
    }
    final last = _changes[requestId]?.lastOrNull;
    final paid = _payments[requestId]?.status == PaymentStatus.confirmed;
    if (!paid) {
      return TripContact(
        paid: false,
        lastChangeReason: last?.$1,
        lastChangeAt: last?.$2,
      );
    }
    if (me == o.driverId) {
      final c = _users[r.customerId];
      return TripContact(
        paid: true,
        customerName: c?.name ?? r.customerName,
        customerPhone: c?.phone ?? '',
        lastChangeReason: last?.$1,
        lastChangeAt: last?.$2,
      );
    }
    final v = _vehicles.where((v) => v.id == o.vehicleId).firstOrNull;
    final provider = _users[o.driverId];
    return TripContact(
      paid: true,
      chauffeurName: o.chauffeurName.isEmpty ? o.driverName : o.chauffeurName,
      chauffeurPhone: o.chauffeurPhone.isEmpty
          ? provider?.phone ?? ''
          : o.chauffeurPhone,
      providerName: (provider?.companyName ?? '').isNotEmpty
          ? provider!.companyName!
          : o.driverName,
      providerPhone: provider?.phone ?? '',
      vehicleModel: v?.model ?? o.vehicleModel,
      vehicleYear: v?.year ?? o.vehicleYear,
      plate: v?.plate ?? '',
      lastChangeReason: last?.$1,
      lastChangeAt: last?.$2,
    );
  }

  @override
  Future<List<Offer>> myOffers() async =>
      _offers.where((o) => o.driverId == _me.id).toList().reversed.toList();

  @override
  Future<TripRequest?> requestById(String id) async {
    for (final r in _requests) {
      if (r.id == id) return r;
    }
    return null;
  }

  @override
  Future<int?> myRatingFor(String requestId) async => _tripRatings[requestId];

  @override
  Future<void> rateTrip(String requestId, int stars) async {
    if (stars < 1 || stars > 5) throw ArgumentError.value(stars, 'stars');
    final r = await requestById(requestId);
    if (r == null ||
        r.customerId != _me.id ||
        r.status != RequestStatus.booked ||
        r.pickupAt.isAfter(_clock())) {
      throw StateError('Diese Fahrt kann noch nicht bewertet werden');
    }
    if (_tripRatings.containsKey(requestId)) {
      throw StateError('Schon bewertet');
    }
    final offer = _offers.firstWhere(
      (o) => o.requestId == requestId && o.status == OfferStatus.accepted,
    );
    _tripRatings[requestId] = stars;
    _ratings.putIfAbsent(offer.driverId, () => []).add(stars);
    notifyListeners();
  }

  @override
  Future<({double? average, int count})> myDriverRating() async {
    final list = _ratings[_me.id] ?? const <int>[];
    return (
      average: list.isEmpty ? null : list.reduce((a, b) => a + b) / list.length,
      count: list.length,
    );
  }

  @override
  Future<Payment?> paymentFor(String requestId) async {
    final p = _payments[requestId];
    if (p == null) return null;
    final me = _me;
    if (me.role == UserRole.admin ||
        p.customerId == me.id ||
        p.driverId == me.id) {
      return _withTrip(p);
    }
    return null;
  }

  @override
  Future<PayInfo> payInfo() async => payInfoValue;

  @override
  Future<void> reportPayment(
    String requestId, {
    required PayMethod method,
    String reference = '',
  }) async {
    final p = _payments[requestId];
    if (p == null || p.customerId != _me.id || p.status != PaymentStatus.due) {
      throw StateError('Nicht erlaubt');
    }
    _payments[requestId] = p.copyWith(
      status: PaymentStatus.reported,
      method: method,
      reference: reference.trim(),
    );
    notifyListeners();
  }

  @override
  Future<void> reportIssue(String requestId, String text) async {
    final p = _payments[requestId];
    if (p == null || p.customerId != _me.id || p.paidOut) {
      throw StateError('Nicht erlaubt');
    }
    _payments[requestId] = p.copyWith(
      issue: text.trim().isEmpty ? 'مشكلة' : text.trim(),
    );
    notifyListeners();
  }

  /// Fahrt-Nachweis aus der Live-Karte an die Zahlung hängen.
  Payment _withTrip(Payment p) {
    final pos = _positions[p.requestId];
    if (pos == null) return p;
    return p.copyWith(
      tripStartedAt: pos.started ? (pos.startedAt ?? pos.updatedAt) : null,
      tripEndedAt: pos.ended ? pos.updatedAt : null,
      routePoints: pos.hasPosition ? 1 : 0,
    );
  }

  void _requireAdmin() {
    if (_me.role != UserRole.admin) throw StateError('Nur Verwaltung');
  }

  @override
  Future<List<Payment>> openPayments() async {
    _requireAdmin();
    return _payments.values
        .where(
          (p) =>
              p.status == PaymentStatus.reported ||
              (p.status == PaymentStatus.confirmed && !p.paidOut),
        )
        .map(_withTrip)
        .toList();
  }

  @override
  Future<void> confirmPayment(String requestId) async {
    _requireAdmin();
    final p = _payments[requestId]!;
    _payments[requestId] = p.copyWith(status: PaymentStatus.confirmed);
    notifyListeners();
  }

  @override
  Future<void> markPaidOut(String requestId) async {
    _requireAdmin();
    final p = _payments[requestId]!;
    if (p.status != PaymentStatus.confirmed) {
      throw StateError('Erst bestätigen');
    }
    if (p.pickupAt != null && p.pickupAt!.isAfter(_clock())) {
      throw StateError('Erst nach der Fahrt');
    }
    _payments[requestId] = p.copyWith(paidOut: true);
    notifyListeners();
  }

  final _chauffeurs = <Chauffeur>[];

  @override
  Future<List<Chauffeur>> myChauffeurs() async =>
      _chauffeurs.where((c) => c.providerId == _me.id).toList();

  @override
  Future<void> addChauffeur({
    required String name,
    required String phone,
    required LicenseGrade grade,
    required DateTime licenseExpires,
    required Uint8List licensePhoto,
    bool isSelf = false,
  }) async {
    final id = _id();
    _photos[id] = licensePhoto;
    _chauffeurs.add(
      Chauffeur(
        id: id,
        providerId: _me.id,
        name: name,
        phone: phone,
        grade: grade,
        licenseExpires: licenseExpires,
        review: ReviewStatus.pending,
        isSelf: isSelf,
        licensePhoto: 'mem/$id',
      ),
    );
    notifyListeners();
  }

  @override
  Future<void> renewChauffeurLicense(
    String chauffeurId, {
    required LicenseGrade grade,
    required DateTime licenseExpires,
    required Uint8List licensePhoto,
  }) async {
    _photos[chauffeurId] = licensePhoto;
    _replaceChauffeur(
      chauffeurId,
      (c) => c.copyWith(
        grade: grade,
        licenseExpires: licenseExpires,
        review: ReviewStatus.pending,
        licensePhoto: 'mem/$chauffeurId',
      ),
    );
  }

  void _replaceChauffeur(String id, Chauffeur Function(Chauffeur) f) {
    final i = _chauffeurs.indexWhere((c) => c.id == id);
    _chauffeurs[i] = f(_chauffeurs[i]);
    notifyListeners();
  }

  @override
  Future<Uint8List?> chauffeurPhotoOf(Chauffeur chauffeur) async =>
      _photos[chauffeur.id];

  @override
  Future<List<Chauffeur>> chauffeursToReview() async {
    _requireAdmin();
    return _chauffeurs.where((c) => c.review == ReviewStatus.pending).toList();
  }

  @override
  Future<void> reviewChauffeur(
    String chauffeurId, {
    required bool approve,
    String? reason,
  }) async {
    _requireAdmin();
    _replaceChauffeur(
      chauffeurId,
      (c) => c.copyWith(
        review: approve ? ReviewStatus.approved : ReviewStatus.rejected,
        rejectReason: approve ? null : reason,
      ),
    );
  }

  final _positions = <String, TripPosition>{};

  /// Für Tests und Vorschau: Position setzen.
  void setPosition(String requestId, TripPosition p) {
    _positions[requestId] = p;
    notifyListeners();
  }

  @override
  Future<String> trackingLink(String requestId) async {
    _positions.putIfAbsent(
      requestId,
      () => const TripPosition(started: false, ended: false),
    );
    return '$trackingPageUrl?t=demo-$requestId';
  }

  String? _requestOfToken(String token) =>
      token.startsWith('demo-') ? token.substring(5) : null;

  @override
  Future<Map<String, dynamic>?> trackInfo(String token) async {
    final id = _requestOfToken(token);
    final r = id == null ? null : await requestById(id);
    if (r == null) return null;
    final p = _positions[r.id];
    return {
      'from': r.from,
      'to': r.to,
      'pickup_at': r.pickupAt.toIso8601String(),
      'started': p?.started ?? false,
      'ended': p?.ended ?? false,
    };
  }

  @override
  Future<void> trackUpdate(
    String token, {
    double? lat,
    double? lng,
    bool end = false,
  }) async {
    final id = _requestOfToken(token);
    if (id == null) throw StateError('unknown');
    final old = _positions[id];
    _positions[id] = TripPosition(
      started: true,
      ended: end,
      lat: lat ?? old?.lat,
      lng: lng ?? old?.lng,
      updatedAt: _clock(),
      startedAt: old?.startedAt ?? _clock(),
    );
    notifyListeners();
  }

  @override
  Future<TripPosition?> tripPosition(String requestId) async =>
      _positions[requestId];

  /// Beispieldaten: zwei Fahrer mit Bewertungen, eine offene Anfrage
  /// mit zwei Angeboten. So sieht man sofort, wie es aussehen wird.
  void _seed() {
    final now = _clock();
    final day = DateTime(now.year, now.month, now.day);
    const agency = AppUser(
      id: 'demo-agency',
      role: UserRole.customer,
      name: 'مدحت',
      phone: '01000000001',
    );
    const ahmed = AppUser(
      id: 'demo-ahmed',
      role: UserRole.driver,
      name: 'أحمد سيد',
      phone: '01000000002',
    );
    const mahmoud = AppUser(
      id: 'demo-mahmoud',
      role: UserRole.driver,
      name: 'محمود حسن',
      phone: '01000000003',
    );
    for (final u in [agency, ahmed, mahmoud]) {
      _users[u.id] = u;
    }
    _ratings[ahmed.id] = [5, 5, 4, 5];
    _ratings[mahmoud.id] = [4, 3, 4];

    Vehicle v(String id, AppUser d, String model, int year, int days) =>
        Vehicle(
          id: id,
          driverId: d.id,
          type: VehicleType.van16,
          model: model,
          plate: 'ق ص ن ${year % 1000}',
          year: year,
          licenseExpires: day.add(Duration(days: days)),
          review: ReviewStatus.approved,
        );
    _vehicles.addAll([
      v('demo-v1', ahmed, 'تويوتا هايس', 2021, 200),
      v('demo-v2', mahmoud, 'مرسيدس سبرينتر', 2019, 90),
    ]);

    final request = TripRequest(
      id: 'demo-r1',
      customerId: agency.id,
      customerName: agency.displayName,
      city: City.luxor,
      from: 'مطار الأقصر',
      to: 'فندق سونستا',
      pickupAt: day.add(const Duration(days: 2, hours: 9)),
      passengers: 6,
      vehicleType: VehicleType.van16,
      status: RequestStatus.open,
      createdAt: now,
    );
    _requests.add(request);
    // Zweite offene Anfrage ohne Angebote, damit neue Fahrer etwas sehen.
    for (final type in VehicleType.values) {
      _requests.add(
        TripRequest(
          id: 'demo-r-${type.name}',
          customerId: 'demo-other',
          customerName: 'إيجيبت تورز',
          city: City.luxor,
          from: 'فندق ستيجنبرجر',
          to: 'معبد الكرنك',
          pickupAt: day.add(const Duration(days: 3, hours: 8)),
          passengers: type.maxPassengers,
          vehicleType: type,
          status: RequestStatus.open,
          createdAt: now,
        ),
      );
    }

    Offer o(
      String id,
      AppUser d,
      Vehicle veh,
      int price, {
      String? requestId,
    }) => Offer(
      id: id,
      requestId: requestId ?? request.id,
      driverId: d.id,
      driverName: d.name,
      vehicleId: veh.id,
      vehicleModel: veh.model,
      vehicleYear: veh.year,
      driverPrice: price,
      status: OfferStatus.pending,
      createdAt: now,
      ratingAverage:
          _ratings[d.id]!.reduce((a, b) => a + b) / _ratings[d.id]!.length,
      ratingCount: _ratings[d.id]!.length,
    );
    _offers.addAll([
      o('demo-o1', ahmed, _vehicles[0], 900),
      o('demo-o2', mahmoud, _vehicles[1], 800),
    ]);

    // Fahrt von gestern, gebucht bei Ahmed: kann bewertet werden.
    _requests.add(
      TripRequest(
        id: 'demo-r0',
        customerId: agency.id,
        customerName: agency.displayName,
        city: City.luxor,
        from: 'فندق ونتر بالاس',
        to: 'وادي الملوك',
        pickupAt: day.subtract(const Duration(hours: 16)),
        passengers: 5,
        vehicleType: VehicleType.van16,
        status: RequestStatus.booked,
        createdAt: now.subtract(const Duration(days: 3)),
      ),
    );
    _offers.add(
      o(
        'demo-o0',
        ahmed,
        _vehicles[0],
        1000,
        requestId: 'demo-r0',
      ).copyWith(status: OfferStatus.accepted),
    );
    _payments['demo-r0'] = Payment(
      requestId: 'demo-r0',
      customerId: agency.id,
      driverId: ahmed.id,
      amount: customerPriceFor(1000),
      driverAmount: 1000,
      status: PaymentStatus.confirmed,
      method: PayMethod.instapay,
      paidOut: true,
      customerName: agency.displayName,
      driverName: ahmed.name,
      driverPhone: ahmed.phone,
    );
  }

  // Backoffice

  /// Gesperrte Nummern mit Grund.
  final blockedPhones = <String, String?>{};

  /// Für Tests: Freigabe der Verwaltung abgelaufen.
  bool adminSessionValid = true;

  num _commission = 0;

  @override
  Future<bool> adminSessionOk() async => adminSessionValid;

  bool _soon(DateTime d, int days) {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    return !d.isAfter(today.add(Duration(days: days)));
  }

  @override
  Future<AdminOverview> adminOverview() async {
    final now = _clock();
    final pays = _payments.values;
    bool sameDay(DateTime d) =>
        d.year == now.year && d.month == now.month && d.day == now.day;
    return AdminOverview({
      'vehicles_pending': _vehicles
          .where((v) => v.review == ReviewStatus.pending)
          .length,
      'chauffeurs_pending': _chauffeurs
          .where((c) => c.review == ReviewStatus.pending)
          .length,
      'payments_reported': pays
          .where((p) => p.status == PaymentStatus.reported)
          .length,
      'payouts_open': pays
          .where((p) => p.status == PaymentStatus.confirmed && !p.paidOut)
          .length,
      'issues_open': pays.where((p) => p.issue != null && !p.paidOut).length,
      'requests_open': _requests
          .where(
            (r) => r.status == RequestStatus.open && r.pickupAt.isAfter(now),
          )
          .length,
      'trips_today': _requests
          .where((r) => r.status == RequestStatus.booked && sameDay(r.pickupAt))
          .length,
      'trips_upcoming': _requests
          .where(
            (r) => r.status == RequestStatus.booked && r.pickupAt.isAfter(now),
          )
          .length,
      'customers': _users.values
          .where((u) => u.role == UserRole.customer)
          .length,
      'drivers': _users.values.where((u) => u.role == UserRole.driver).length,
      'blocked': blockedPhones.length,
      'expiring': (await adminExpiring()).length,
      'revenue_month': pays
          .where((p) => p.status == PaymentStatus.confirmed)
          .fold(0, (s, p) => s + p.amount - p.driverAmount),
      'volume_month': pays
          .where((p) => p.status == PaymentStatus.confirmed)
          .fold(0, (s, p) => s + p.amount),
    });
  }

  @override
  Future<List<AdminTrip>> adminTrips() async {
    final list = [
      for (final r in _requests)
        () {
          final accepted = _offers
              .where(
                (o) => o.requestId == r.id && o.status == OfferStatus.accepted,
              )
              .firstOrNull;
          final pay = _payments[r.id];
          return AdminTrip(
            id: r.id,
            city: r.city.name,
            from: r.from,
            to: r.to,
            pickupAt: r.pickupAt,
            passengers: r.passengers,
            vehicleType: r.vehicleType,
            status: r.status,
            customer: r.customerName,
            customerPhone: _users[r.customerId]?.phone ?? '',
            offers: _offers.where((o) => o.requestId == r.id).length,
            driver: accepted?.driverName,
            driverPhone: accepted == null
                ? null
                : _users[accepted.driverId]?.phone,
            customerPrice: accepted?.customerPrice,
            driverPrice: accepted?.driverPrice,
            payment: pay?.status,
            paidOut: pay?.paidOut ?? false,
            issue: pay?.issue,
            stars: _tripRatings[r.id],
          );
        }(),
    ]..sort((a, b) => b.pickupAt.compareTo(a.pickupAt));
    return list;
  }

  @override
  Future<List<AdminUserRow>> adminUsers() async => [
    for (final u in _users.values.where((u) => u.role != UserRole.admin))
      AdminUserRow(
        id: u.id,
        role: u.role,
        name: u.name,
        phone: u.phone,
        company: u.companyName,
        createdAt: _clock(),
        blocked: blockedPhones.containsKey(u.phone),
        blockReason: blockedPhones[u.phone],
        requests: _requests.where((r) => r.customerId == u.id).length,
        vehicles: _vehicles.where((v) => v.driverId == u.id).length,
        trips: _offers
            .where(
              (o) => o.driverId == u.id && o.status == OfferStatus.accepted,
            )
            .length,
        rating: (_ratings[u.id] ?? const []).isEmpty
            ? null
            : _ratings[u.id]!.reduce((a, b) => a + b) / _ratings[u.id]!.length,
        ratings: (_ratings[u.id] ?? const []).length,
      ),
  ];

  @override
  Future<void> adminSetBlocked(
    String phone,
    bool blocked, {
    String? reason,
  }) async {
    if (blocked) {
      blockedPhones[phone] = reason;
    } else {
      blockedPhones.remove(phone);
    }
    notifyListeners();
  }

  @override
  Future<List<ExpiringItem>> adminExpiring({int days = 30}) async => [
    for (final v in _vehicles.where(
      (v) => v.review == ReviewStatus.approved && _soon(v.licenseExpires, days),
    ))
      ExpiringItem(
        isVehicle: true,
        id: v.id,
        title: '${v.model} ${v.year} · ${v.plate}',
        expires: v.licenseExpires,
        owner: _users[v.driverId]?.name ?? '',
        ownerPhone: _users[v.driverId]?.phone ?? '',
      ),
    for (final c in _chauffeurs.where(
      (c) => c.review == ReviewStatus.approved && _soon(c.licenseExpires, days),
    ))
      ExpiringItem(
        isVehicle: false,
        id: c.id,
        title: '${c.name} · ${c.phone}',
        expires: c.licenseExpires,
        owner: _users[c.providerId]?.name ?? '',
        ownerPhone: _users[c.providerId]?.phone ?? '',
      ),
  ]..sort((a, b) => a.expires.compareTo(b.expires));

  @override
  Future<(List<IssueItem>, List<RatingItem>)> adminFeedback() async {
    String route(String id) {
      final r = _requests.where((r) => r.id == id).firstOrNull;
      return r == null ? '' : '${r.from} - ${r.to}';
    }

    return (
      [
        for (final p in _payments.values.where((p) => p.issue != null))
          IssueItem(
            requestId: p.requestId,
            text: p.issue!,
            route: route(p.requestId),
            customer: p.customerName,
            customerPhone: _users[p.customerId]?.phone ?? '',
            driver: p.driverName,
            driverPhone: p.driverPhone,
            pickupAt: p.pickupAt,
            paidOut: p.paidOut,
          ),
      ],
      [
        for (final e in _tripRatings.entries)
          RatingItem(
            stars: e.value,
            route: route(e.key),
            customer:
                _requests
                    .where((r) => r.id == e.key)
                    .firstOrNull
                    ?.customerName ??
                '',
            driver: _payments[e.key]?.driverName ?? '',
          ),
      ],
    );
  }

  @override
  Future<void> adminClearIssue(String requestId) async {
    final p = _payments[requestId];
    if (p != null) _payments[requestId] = p.copyWith(clearIssue: true);
    notifyListeners();
  }

  @override
  Future<AdminSettings> adminSettings() async => AdminSettings(
    commissionPercent: _commission,
    instapay: payInfoValue.instapay,
    wallet: payInfoValue.wallet,
  );

  @override
  Future<void> adminSaveSettings({
    required num commissionPercent,
    required String instapay,
    required String wallet,
  }) async {
    _commission = commissionPercent;
    payInfoValue = PayInfo(
      instapay: instapay.trim().isEmpty ? null : instapay.trim(),
      wallet: wallet.trim().isEmpty ? null : wallet.trim(),
    );
    notifyListeners();
  }

  @override
  Future<int> adminLockOtherDevices() async => 0;
}
