import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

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

/// Echte Datenbank bei Supabase. Tabellen und Regeln:
/// supabase/migrations/20261213000000_init.sql
///
/// Testphase: Anmeldung ohne SMS (anonym + Profil mit Handynummer).
/// InstaPay-Zahlungslink (Sherif, 14.12.2026).
const defaultInstapayLink = 'https://ipn.eg/S/dreamguide2/instapay/5fRUWT';

class SupabaseBackend extends Backend {
  SupabaseBackend(this._db);

  final SupabaseClient _db;
  AppUser? _user;

  /// Provision aus den Einstellungen (nur für angemeldete Nutzer lesbar).
  Future<void> _loadSettings() async {
    try {
      final row = await _db
          .from('settings')
          .select('commission_percent')
          .maybeSingle();
      final pct = row?['commission_percent'];
      if (pct != null) commissionPercent = num.parse(pct.toString()).round();
    } catch (_) {}
  }

  /// Lädt ein vorhandenes Profil, wenn das Handy noch angemeldet ist.
  Future<void> restore() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return;
    final row = await _myProfile();
    if (row != null) {
      _user = _profile(row);
      await _loadSettings();
      _listen();
      notifyListeners();
    }
  }

  RealtimeChannel? _channel;

  /// Live-Hinweise, solange die App offen ist. Die Datenbank schickt nur,
  /// was dieser Nutzer laut Zugriffsregeln sehen darf.
  void _listen() {
    _channel?.unsubscribe();
    final user = _user;
    if (user == null) return;
    final ch = _db.channel('live-${user.id}');
    switch (user.role) {
      case UserRole.customer:
        ch.onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'offers',
          callback: (_) => notice('وصل عرض جديد على طلبك'),
        );
      case UserRole.driver:
        ch
          ..onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'requests',
            callback: (p) => _newRequest(p.newRecord),
          )
          ..onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'offers',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'driver_id',
              value: user.id,
            ),
            callback: (p) {
              final status = p.newRecord['status'];
              if (status == 'accepted') notice('تم قبول عرضك');
              if (status == 'rejected') notifyListeners();
            },
          )
          ..onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'payments',
            callback: (p) {
              if (p.newRecord['paid_out_at'] != null &&
                  p.oldRecord['paid_out_at'] == null) {
                notice('تم تحويل مستحقاتك');
              } else {
                notifyListeners();
              }
            },
          );
      case UserRole.admin:
        ch.onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'payments',
          callback: (p) {
            if (p.newRecord['status'] == 'reported') {
              notice('شركة أبلغت عن دفع مبلغ');
            }
          },
        );
        ch.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'vehicles',
          callback: (p) {
            if (p.newRecord['review'] == 'pending') {
              notice('سيارة جديدة تحتاج مراجعة');
            }
          },
        );
    }
    _channel = ch..subscribe();
  }

  Future<void> _newRequest(Map<String, dynamic> r) async {
    final now = today();
    final mine = await myVehicles();
    if (mine.any((v) => v.canWork(now) && v.type.name == r['class'])) {
      notice('طلب جديد يناسب سيارتك');
    }
  }

  @override
  AppUser? get currentUser => _user;

  @override
  DateTime today() => DateTime.now();

  String get _uid => _db.auth.currentUser!.id;

  /// Eigenes Profil mit Telefonnummer (die Spalte ist sonst gesperrt).
  Future<Map<String, dynamic>?> _myProfile() async {
    final row = await _db.rpc<dynamic>('my_profile');
    if (row is Map<String, dynamic> && row['id'] != null) return row;
    if (row is List && row.isNotEmpty) {
      final first = row.first as Map<String, dynamic>;
      if (first['id'] != null) return first;
    }
    return null;
  }

  /// Telefonnummern, soweit die Datenbank sie mir zeigt (sonst fehlen sie).
  Future<Map<String, String>> _phones(Iterable<String> ids) async {
    if (ids.isEmpty) return {};
    final rows = await _db.rpc<List<dynamic>>(
      'contact_phones',
      params: {'p_ids': ids.toSet().toList()},
    );
    return {
      for (final r in rows.cast<Map<String, dynamic>>())
        if (r['phone'] != null) r['id'] as String: r['phone'] as String,
    };
  }

  static AppUser _profile(Map<String, dynamic> r) => AppUser(
    id: r['id'] as String,
    role: UserRole.values.byName(r['role'] as String),
    name: r['name'] as String,
    phone: r['phone'] as String,
    companyName: r['company_name'] as String?,
  );

  /// Anonyme Sitzung, falls noch keine da ist. Ohne Verbindung bricht sie
  /// nach 20 Sekunden ab, damit die App eine Meldung zeigen kann.
  Future<void> _session() async {
    if (_db.auth.currentUser != null) return;
    await _db.auth.signInAnonymously().timeout(const Duration(seconds: 20));
  }

  @override
  Future<AppUser> signIn({
    required UserRole role,
    required String name,
    required String phone,
    String? companyName,
    String? nationalId,
  }) async {
    await _session();
    // Gleiche Nummer und Rolle schon bekannt: Daten des alten Kontos
    // übernehmen (Testphase ohne SMS-Code).
    try {
      await _db.rpc<bool>(
        'claim_profile',
        params: {'p_phone': phone, 'p_role': role.name},
      );
    } catch (_) {}
    // Kein Upsert: Telefonnummern sind nur über my_profile() lesbar, und
    // ein Upsert bräuchte Leserechte auf alle Spalten.
    final data = {
      'role': role.name,
      'name': name,
      'phone': phone,
      'company_name': companyName,
    };
    final updated = await _db
        .from('profiles')
        .update(data)
        .eq('id', _uid)
        .select('id');
    if (updated.isEmpty) {
      await _db.from('profiles').insert({'id': _uid, ...data}).select('id');
    }
    final row = (await _myProfile())!;
    if (role == UserRole.driver && nationalId != null) {
      await _db.from('driver_details').upsert({
        'driver_id': _uid,
        'national_id': nationalId,
      });
    }
    _user = _profile(row);
    await _loadSettings();
    _listen();
    notifyListeners();
    return _user!;
  }

  @override
  Future<AppUser?> signInWithPhone(String phone) async {
    await _session();
    final role = await _db.rpc<String?>(
      'login_with_phone',
      params: {'p_phone': phone},
    );
    if (role == null) return null;
    final row = await _myProfile();
    if (row == null) return null;
    _user = _profile(row);
    await _loadSettings();
    _listen();
    notifyListeners();
    return _user;
  }

  @override
  bool get pinsActive => true;

  @override
  Future<bool> hasPin(String phone) async {
    await _session();
    try {
      return await _db.rpc<bool>('has_pin', params: {'p_phone': phone});
    } catch (_) {
      return false; // Datenbank noch ohne PIN-Funktion
    }
  }

  @override
  Future<String> verifyPin(String phone, String pin) =>
      _db.rpc<String>('verify_pin', params: {'p_phone': phone, 'p_pin': pin});

  @override
  Future<bool> setMyPin(String pin) =>
      _db.rpc<bool>('set_my_pin', params: {'p_pin': pin});

  @override
  Future<bool> adminUnlock(String pin) async {
    await _session();
    try {
      return await _db.rpc<bool>('admin_unlock', params: {'p_pin': pin});
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> codeRequired() async {
    try {
      return await _db
          .rpc<bool>('code_required')
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      return false; // Datenbank noch ohne Code-Funktion
    }
  }

  @override
  Future<String> requestCode(String phone) async {
    await _session();
    return _db.rpc<String>('request_code', params: {'p_phone': phone});
  }

  @override
  Future<bool> verifyCode(String phone, String code) =>
      _db.rpc<bool>('verify_code', params: {'p_phone': phone, 'p_code': code});

  @override
  Future<void> registerPushToken(String token) async {
    if (_db.auth.currentUser == null) return;
    await _db.from('push_tokens').upsert({
      'token': token,
      'user_id': _uid,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<void> removePushToken(String token) async {
    if (_db.auth.currentUser == null) return;
    await _db.from('push_tokens').delete().eq('token', token);
  }

  @override
  Future<String> deleteAccount() async {
    final check = await _db.rpc<String>(
      'delete_my_account',
      params: {'p_check_only': true},
    );
    if (check != 'ok') return check;
    // Lizenzfotos zuerst, danach kann der Nutzer sie nicht mehr erreichen.
    try {
      final bucket = _db.storage.from('licenses');
      final files = await bucket.list(path: _uid);
      if (files.isNotEmpty) {
        await bucket.remove([for (final f in files) '$_uid/${f.name}']);
      }
    } catch (_) {}
    final result = await _db.rpc<String>('delete_my_account');
    if (result != 'ok') return result;
    await signOut();
    return result;
  }

  @override
  Future<void> signOut() async {
    await _channel?.unsubscribe();
    _channel = null;
    await _db.auth.signOut();
    _user = null;
    notifyListeners();
  }

  static DateTime _date(Object? v) => DateTime.parse(v as String);
  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static Vehicle _vehicle(Map<String, dynamic> r) => Vehicle(
    id: r['id'] as String,
    driverId: r['driver_id'] as String,
    type: VehicleType.fromName(r['class'] as String),
    model: r['model'] as String,
    plate: r['plate'] as String,
    year: r['year'] as int,
    licenseExpires: _date(r['license_expires']),
    review: ReviewStatus.values.byName(r['review'] as String),
    rejectReason: r['reject_reason'] as String?,
    licensePhoto: r['license_photo'] as String?,
    color: r['color'] as String? ?? '',
    ownerName: r['owner_name'] as String? ?? '',
    seats: r['seats'] as int?,
    chassisNo: r['chassis_no'] as String? ?? '',
    photos: _strings(r['photos']),
  );

  static List<String> _strings(Object? v) =>
      v is List ? v.cast<String>() : const [];

  static const _requestSelect =
      '*, customer:profiles!requests_customer_id_fkey(name)';

  static TripRequest _request(Map<String, dynamic> r) {
    final c = r['customer'] as Map<String, dynamic>?;
    return TripRequest(
      id: r['id'] as String,
      customerId: r['customer_id'] as String,
      customerName: c?['name'] as String? ?? '',
      city: City.values.byName(r['city'] as String),
      from: r['from_place'] as String,
      to: r['to_place'] as String,
      pickupAt: _date(r['pickup_at']).toLocal(),
      passengers: r['passengers'] as int,
      vehicleType: r['class'] == null
          ? null
          : VehicleType.fromName(r['class'] as String),
      service: ServiceKind.fromName(r['service'] as String?),
      status: RequestStatus.values.byName(r['status'] as String),
      createdAt: _date(r['created_at']).toLocal(),
      notes: r['notes'] as String? ?? '',
    );
  }

  @override
  Future<List<Vehicle>> myVehicles() async {
    final rows = await _db
        .from('vehicles')
        .select()
        .eq('driver_id', _uid)
        .order('created_at');
    return rows.map(_vehicle).toList();
  }

  /// Lizenzfotos liegen im privaten Speicher „licenses“ unter
  /// `fahrer-id/fahrzeug-id-zeit.jpg`.
  Future<String> _uploadPhoto(String vehicleId, Uint8List bytes) async {
    final path =
        '$_uid/$vehicleId-${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _db.storage
        .from('licenses')
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        );
    return path;
  }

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
    final row = await _db
        .from('vehicles')
        .insert({
          'driver_id': _uid,
          'class': type.name,
          'model': model,
          'plate': plate,
          'year': year,
          'license_expires': _day(licenseExpires),
          'color': color,
          'owner_name': ownerName,
          'seats': seats,
          'chassis_no': chassisNo.isEmpty ? null : chassisNo,
        })
        .select('id')
        .single();
    if (licensePhoto != null) {
      final id = row['id'] as String;
      final path = await _uploadPhoto(id, licensePhoto);
      await _db.from('vehicles').update({'license_photo': path}).eq('id', id);
    }
    if (photos.isNotEmpty) {
      await setVehiclePhotos(row['id'] as String, photos);
    }
    notifyListeners();
  }

  @override
  Future<void> setVehiclePhotos(
    String vehicleId,
    List<Uint8List> photos,
  ) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final paths = <String>[];
    for (var i = 0; i < photos.length; i++) {
      final path = '$_uid/$vehicleId-${i + 1}-$stamp.jpg';
      await _db.storage
          .from('vehicle-photos')
          .uploadBinary(
            path,
            photos[i],
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
      paths.add(path);
    }
    await _db.from('vehicles').update({'photos': paths}).eq('id', vehicleId);
    notifyListeners();
  }

  final _photoCache = <String, Uint8List>{};

  @override
  Future<Uint8List?> vehiclePhoto(String path) async {
    final hit = _photoCache[path];
    if (hit != null) return hit;
    try {
      final bytes = await _db.storage.from('vehicle-photos').download(path);
      return _photoCache[path] = bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> renewLicense(
    String vehicleId,
    DateTime licenseExpires, {
    Uint8List? licensePhoto,
  }) async {
    // Die Datenbank setzt das Fahrzeug dabei automatisch auf „in Prüfung“.
    await _db
        .from('vehicles')
        .update({
          'license_expires': _day(licenseExpires),
          if (licensePhoto != null)
            'license_photo': await _uploadPhoto(vehicleId, licensePhoto),
        })
        .eq('id', vehicleId);
    notifyListeners();
  }

  @override
  Future<Uint8List?> licensePhotoOf(Vehicle vehicle) async {
    final path = vehicle.licensePhoto;
    if (path == null) return null;
    return _db.storage.from('licenses').download(path);
  }

  @override
  Future<List<Vehicle>> allVehicles() async {
    final rows = await _db.from('vehicles').select().order('created_at');
    return rows.map(_vehicle).toList();
  }

  @override
  Future<void> setLicenseExpiry(String vehicleId, DateTime date) async {
    await _db
        .from('vehicles')
        .update({'license_expires': _day(date)})
        .eq('id', vehicleId);
    notifyListeners();
  }

  @override
  Future<List<Vehicle>> vehiclesToReview() async {
    final rows = await _db
        .from('vehicles')
        .select()
        .eq('review', 'pending')
        .order('created_at');
    return rows.map(_vehicle).toList();
  }

  @override
  Future<String> driverName(String driverId) async {
    final row = await _db
        .from('profiles')
        .select('name, company_name')
        .eq('id', driverId)
        .maybeSingle();
    if (row == null) return '';
    final phone = (await _phones([driverId]))[driverId] ?? '';
    final details = await _db
        .from('driver_details')
        .select('national_id')
        .eq('driver_id', driverId)
        .maybeSingle();
    final company = row['company_name'] as String?;
    return [
      phone.isEmpty ? '${row['name']}' : '${row['name']} ($phone)',
      if (details != null) 'الرقم القومي: ${details['national_id']}',
      if (company != null && company.isNotEmpty) 'الشركة: $company',
    ].join('\n');
  }

  @override
  Future<void> reviewVehicle(
    String vehicleId, {
    required bool approve,
    String? reason,
  }) async {
    await _db
        .from('vehicles')
        .update({
          'review': approve ? 'approved' : 'rejected',
          'reject_reason': approve ? null : reason,
        })
        .eq('id', vehicleId);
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
    await _db.from('requests').insert({
      'customer_id': _uid,
      'city': city.name,
      'from_place': from,
      'to_place': to,
      'pickup_at': pickupAt.toUtc().toIso8601String(),
      'passengers': passengers,
      'service': service.name,
      'class': vehicleType?.name,
      'notes': notes,
    });
    notifyListeners();
  }

  @override
  Future<List<TripRequest>> myRequests() async {
    final rows = await _db
        .from('requests')
        .select(_requestSelect)
        .eq('customer_id', _uid)
        .order('created_at', ascending: false);
    return rows.map(_request).toList();
  }

  @override
  Future<List<Offer>> offersFor(String requestId) async {
    final rows = await _db
        .from('offers')
        .select(
          '*, driver:profiles!offers_driver_id_fkey(name), '
          'vehicle:vehicles(model, year, photos)',
        )
        .eq('request_id', requestId)
        .order('customer_price');
    final driverIds = rows.map((r) => r['driver_id'] as String).toSet();
    final ratings = driverIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await _db
              .from('driver_ratings')
              .select()
              .inFilter('driver_id', driverIds.toList());
    final byDriver = {for (final r in ratings) r['driver_id'] as String: r};
    return rows.map((r) {
      final rating = byDriver[r['driver_id']];
      return Offer(
        id: r['id'] as String,
        requestId: r['request_id'] as String,
        driverId: r['driver_id'] as String,
        driverName: (r['driver'] as Map?)?['name'] as String? ?? '',
        vehicleId: r['vehicle_id'] as String? ?? '',
        vehicleModel: (r['vehicle'] as Map?)?['model'] as String? ?? '',
        vehicleYear: (r['vehicle'] as Map?)?['year'] as int? ?? 0,
        vehiclePhotos: _strings((r['vehicle'] as Map?)?['photos']),
        driverPrice: r['driver_price'] as int,
        storedCustomerPrice: r['customer_price'] as int?,
        status: OfferStatus.values.byName(r['status'] as String),
        createdAt: _date(r['created_at']),
        ratingAverage: rating == null
            ? null
            : double.parse(rating['average'].toString()),
        ratingCount: rating == null ? 0 : rating['count'] as int,
      );
    }).toList();
  }

  @override
  Future<void> acceptOffer(String offerId) async {
    await _db.rpc<void>('accept_offer', params: {'offer_id': offerId});
    notifyListeners();
  }

  @override
  Future<List<TripRequest>> openRequestsForDriver() async {
    final now = today();
    final classes = (await myVehicles())
        .where((v) => v.canWork(now))
        .map((v) => v.type.name)
        .toSet()
        .toList();
    if (classes.isEmpty) return [];
    final offered = await _db
        .from('offers')
        .select('request_id')
        .eq('driver_id', _uid);
    final done = offered.map((r) => r['request_id']).toSet();
    final rows = await _db
        .from('requests')
        .select(_requestSelect)
        .eq('status', 'open')
        .inFilter('class', classes)
        .gte('pickup_at', DateTime.now().toUtc().toIso8601String())
        .order('pickup_at');
    return rows.where((r) => !done.contains(r['id'])).map(_request).toList();
  }

  @override
  Future<void> sendOffer({
    required String requestId,
    required String vehicleId,
    required String chauffeurId,
    required int driverPrice,
  }) async {
    // Provision und Endpreis setzt die Datenbank selbst.
    await _db.from('offers').insert({
      'request_id': requestId,
      'driver_id': _uid,
      'vehicle_id': vehicleId,
      'chauffeur_id': chauffeurId,
      'driver_price': driverPrice,
      'commission_percent': 0,
      'customer_price': 0,
    });
    notifyListeners();
  }

  @override
  Future<List<Offer>> myOffers() async {
    final rows = await _db
        .from('offers')
        .select(
          '*, vehicle:vehicles(model, year), '
          'chauffeur:chauffeurs(name, phone, is_self)',
        )
        .eq('driver_id', _uid)
        .order('created_at', ascending: false);
    return rows
        .map(
          (r) => Offer(
            id: r['id'] as String,
            requestId: r['request_id'] as String,
            driverId: _uid,
            driverName: _user?.name ?? '',
            vehicleId: r['vehicle_id'] as String? ?? '',
            vehicleModel: (r['vehicle'] as Map?)?['model'] as String? ?? '',
            vehicleYear: (r['vehicle'] as Map?)?['year'] as int? ?? 0,
            driverPrice: r['driver_price'] as int,
            status: OfferStatus.values.byName(r['status'] as String),
            createdAt: _date(r['created_at']),
            chauffeurId: r['chauffeur_id'] as String?,
            chauffeurName: (r['chauffeur'] as Map?)?['name'] as String? ?? '',
            chauffeurPhone: (r['chauffeur'] as Map?)?['phone'] as String? ?? '',
            chauffeurIsSelf:
                (r['chauffeur'] as Map?)?['is_self'] as bool? ?? false,
          ),
        )
        .toList();
  }

  @override
  Future<void> changeOffer(
    String requestId, {
    String? vehicleId,
    String? chauffeurId,
    required String reason,
  }) async {
    await _db.rpc<void>(
      'change_offer',
      params: {
        'p_request': requestId,
        'p_vehicle': vehicleId,
        'p_chauffeur': chauffeurId,
        'p_reason': reason,
      },
    );
    notifyListeners();
  }

  @override
  Future<TripContact?> tripContact(String requestId) async {
    final row = await _db.rpc<dynamic>(
      'trip_contact',
      params: {'p_request': requestId},
    );
    return row is Map<String, dynamic> ? TripContact.fromJson(row) : null;
  }

  @override
  Future<TripRequest?> requestById(String id) async {
    final row = await _db
        .from('requests')
        .select(_requestSelect)
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : _request(row);
  }

  @override
  Future<int?> myRatingFor(String requestId) async {
    final row = await _db
        .from('ratings')
        .select('stars')
        .eq('request_id', requestId)
        .maybeSingle();
    return row?['stars'] as int?;
  }

  @override
  Future<void> rateTrip(String requestId, int stars) async {
    // Fahrer und Prüfung (gebucht, Abholzeit vorbei) bestimmt die Datenbank.
    await _db.rpc<void>(
      'rate_trip',
      params: {'p_request': requestId, 'p_stars': stars},
    );
    notifyListeners();
  }

  @override
  Future<({double? average, int count})> myDriverRating() async {
    final row = await _db
        .from('driver_ratings')
        .select()
        .eq('driver_id', _uid)
        .maybeSingle();
    if (row == null) return (average: null, count: 0);
    return (
      average: double.parse(row['average'].toString()),
      count: row['count'] as int,
    );
  }

  static const _paymentSelect =
      '*, customer:profiles!payments_customer_id_fkey(name), '
      'driver:profiles!payments_driver_id_fkey(name), '
      'request:requests(pickup_at, '
      'trip_tracking(started_at, ended_at), trip_points(count))';

  static Payment _payment(Map<String, dynamic> r) => Payment(
    requestId: r['request_id'] as String,
    customerId: r['customer_id'] as String,
    driverId: r['driver_id'] as String,
    amount: r['amount'] as int,
    driverAmount: r['driver_amount'] as int,
    status: PaymentStatus.values.byName(r['status'] as String),
    method: PayMethod.fromName(r['method'] as String?),
    reference: r['reference'] as String?,
    paidOut: r['paid_out_at'] != null,
    customerName: (r['customer'] as Map?)?['name'] as String? ?? '',
    driverName: (r['driver'] as Map?)?['name'] as String? ?? '',
    driverPhone: (r['driver'] as Map?)?['phone'] as String? ?? '',
    pickupAt: (r['request'] as Map?)?['pickup_at'] == null
        ? null
        : _date((r['request'] as Map)['pickup_at']).toLocal(),
    issue: r['issue'] as String?,
    tripStartedAt: _tripTime(r, 'started_at'),
    tripEndedAt: _tripTime(r, 'ended_at'),
    routePoints: _pointCount(r),
  );

  static Map? _tracking(Map<String, dynamic> r) {
    final t = (r['request'] as Map?)?['trip_tracking'];
    if (t is List) return t.isEmpty ? null : t.first as Map;
    return t as Map?;
  }

  static DateTime? _tripTime(Map<String, dynamic> r, String key) {
    final v = _tracking(r)?[key];
    return v == null ? null : _date(v).toLocal();
  }

  static int _pointCount(Map<String, dynamic> r) {
    final p = (r['request'] as Map?)?['trip_points'];
    if (p is List && p.isNotEmpty) {
      return (p.first as Map)['count'] as int? ?? 0;
    }
    return 0;
  }

  @override
  Future<Payment?> paymentFor(String requestId) async {
    final row = await _db
        .from('payments')
        .select(_paymentSelect)
        .eq('request_id', requestId)
        .maybeSingle();
    return row == null ? null : _payment(row);
  }

  @override
  Future<PayInfo> payInfo() async {
    final row = await _db
        .from('settings')
        .select('pay_instapay, pay_wallet')
        .maybeSingle();
    final instapay = row?['pay_instapay'] as String?;
    return PayInfo(
      // Bis der Link in den Einstellungen steht: Sherifs InstaPay-Link.
      instapay: (instapay ?? '').isEmpty ? defaultInstapayLink : instapay,
      wallet: row?['pay_wallet'] as String?,
    );
  }

  @override
  Future<void> reportPayment(
    String requestId, {
    required PayMethod method,
    String reference = '',
  }) async {
    await _db.rpc<void>(
      'report_payment',
      params: {
        'p_request': requestId,
        'p_method': method.name,
        'p_reference': reference,
      },
    );
    notifyListeners();
  }

  @override
  Future<void> reportIssue(String requestId, String text) async {
    await _db.rpc<void>(
      'report_issue',
      params: {'p_request': requestId, 'p_text': text},
    );
    notifyListeners();
  }

  @override
  Future<List<Payment>> openPayments() async {
    final rows = await _db
        .from('payments')
        .select(_paymentSelect)
        .or('status.eq.reported,and(status.eq.confirmed,paid_out_at.is.null)')
        .order('reported_at');
    final phones = await _phones(rows.map((r) => r['driver_id'] as String));
    return rows.map((r) {
      final driver = {
        ...?(r['driver'] as Map<String, dynamic>?),
        'phone': phones[r['driver_id']],
      };
      return _payment({...r, 'driver': driver});
    }).toList();
  }

  @override
  Future<void> confirmPayment(String requestId) async {
    await _db.rpc<void>('confirm_payment', params: {'p_request': requestId});
    notifyListeners();
  }

  @override
  Future<void> markPaidOut(String requestId) async {
    await _db.rpc<void>('mark_paid_out', params: {'p_request': requestId});
    notifyListeners();
  }

  static Chauffeur _chauffeur(Map<String, dynamic> r) => Chauffeur(
    id: r['id'] as String,
    providerId: r['provider_id'] as String,
    name: r['name'] as String,
    phone: r['phone'] as String,
    grade: LicenseGrade.fromName(r['license_grade'] as String),
    licenseExpires: _date(r['license_expires']),
    review: ReviewStatus.values.byName(r['review'] as String),
    isSelf: r['is_self'] as bool? ?? false,
    licensePhoto: r['license_photo'] as String?,
    rejectReason: r['reject_reason'] as String?,
  );

  @override
  Future<List<Chauffeur>> myChauffeurs() async {
    final rows = await _db
        .from('chauffeurs')
        .select()
        .eq('provider_id', _uid)
        .order('created_at');
    return rows.map(_chauffeur).toList();
  }

  @override
  Future<void> addChauffeur({
    required String name,
    required String phone,
    required LicenseGrade grade,
    required DateTime licenseExpires,
    required Uint8List licensePhoto,
    bool isSelf = false,
  }) async {
    final row = await _db
        .from('chauffeurs')
        .insert({
          'provider_id': _uid,
          'name': name,
          'phone': phone,
          'license_grade': grade.name,
          'license_expires': _day(licenseExpires),
          'is_self': isSelf,
        })
        .select('id')
        .single();
    final id = row['id'] as String;
    final path = await _uploadPhoto('fahrer-$id', licensePhoto);
    await _db.from('chauffeurs').update({'license_photo': path}).eq('id', id);
    notifyListeners();
  }

  @override
  Future<void> renewChauffeurLicense(
    String chauffeurId, {
    required LicenseGrade grade,
    required DateTime licenseExpires,
    required Uint8List licensePhoto,
  }) async {
    final path = await _uploadPhoto('fahrer-$chauffeurId', licensePhoto);
    // Die Datenbank setzt den Fahrer dabei wieder auf „in Prüfung“.
    await _db
        .from('chauffeurs')
        .update({
          'license_grade': grade.name,
          'license_expires': _day(licenseExpires),
          'license_photo': path,
        })
        .eq('id', chauffeurId);
    notifyListeners();
  }

  @override
  Future<Uint8List?> chauffeurPhotoOf(Chauffeur chauffeur) async {
    final path = chauffeur.licensePhoto;
    if (path == null) return null;
    return _db.storage.from('licenses').download(path);
  }

  @override
  Future<List<Chauffeur>> chauffeursToReview() async {
    final rows = await _db
        .from('chauffeurs')
        .select()
        .eq('review', 'pending')
        .order('created_at');
    return rows.map(_chauffeur).toList();
  }

  @override
  Future<void> reviewChauffeur(
    String chauffeurId, {
    required bool approve,
    String? reason,
  }) async {
    await _db
        .from('chauffeurs')
        .update({
          'review': approve ? 'approved' : 'rejected',
          'reject_reason': approve ? null : reason,
        })
        .eq('id', chauffeurId);
    notifyListeners();
  }

  @override
  Future<String> trackingLink(String requestId) async {
    final token = await _db.rpc<String>(
      'tracking_link',
      params: {'p_request': requestId},
    );
    return '$trackingPageUrl?t=$token';
  }

  @override
  Future<TripPosition?> tripPosition(String requestId) async {
    final r = await _db
        .from('trip_tracking')
        .select()
        .eq('request_id', requestId)
        .maybeSingle();
    if (r == null) return null;
    return TripPosition(
      startedAt: r['started_at'] == null
          ? null
          : _date(r['started_at']).toLocal(),
      started: r['started_at'] != null,
      ended: r['ended_at'] != null,
      lat: (r['lat'] as num?)?.toDouble(),
      lng: (r['lng'] as num?)?.toDouble(),
      updatedAt: r['updated_at'] == null
          ? null
          : _date(r['updated_at']).toLocal(),
    );
  }

  @override
  Future<Map<String, dynamic>?> trackInfo(String token) async {
    final r = await _db.rpc<dynamic>('track_info', params: {'p_token': token});
    return r == null ? null : Map<String, dynamic>.from(r as Map);
  }

  @override
  Future<void> trackUpdate(
    String token, {
    double? lat,
    double? lng,
    bool end = false,
  }) async {
    await _db.rpc<void>(
      'track_update',
      params: {'p_token': token, 'p_lat': lat, 'p_lng': lng, 'p_end': end},
    );
  }

  // Backoffice

  Map<String, dynamic> _map(Object? v) =>
      Map<String, dynamic>.from((v ?? const {}) as Map);

  List<Map<String, dynamic>> _list(Object? v) => [
    for (final e in (v ?? const []) as List) _map(e),
  ];

  @override
  Future<bool> adminSessionOk() async {
    try {
      return await _db.rpc<bool>('admin_session_ok');
    } catch (_) {
      return true; // Datenbank noch ohne Backoffice-Funktionen
    }
  }

  @override
  Future<AdminOverview> adminOverview() async =>
      AdminOverview.fromJson(_map(await _db.rpc<dynamic>('admin_overview')));

  @override
  Future<List<AdminTrip>> adminTrips() async =>
      _list(await _db.rpc<dynamic>('admin_requests'))
          .map(AdminTrip.fromJson)
          .toList();

  @override
  Future<List<AdminUserRow>> adminUsers() async =>
      _list(await _db.rpc<dynamic>('admin_users'))
          .map(AdminUserRow.fromJson)
          .toList();

  @override
  Future<void> adminSetBlocked(
    String phone,
    bool blocked, {
    String? reason,
  }) async {
    await _db.rpc<void>(
      'admin_set_blocked',
      params: {'p_phone': phone, 'p_blocked': blocked, 'p_reason': reason},
    );
    notifyListeners();
  }

  @override
  Future<List<ExpiringItem>> adminExpiring({int days = 30}) async =>
      _list(await _db.rpc<dynamic>('admin_expiring', params: {'p_days': days}))
          .map(ExpiringItem.fromJson)
          .toList();

  @override
  Future<(List<IssueItem>, List<RatingItem>)> adminFeedback() async {
    final j = _map(await _db.rpc<dynamic>('admin_feedback'));
    return (
      _list(j['issues']).map(IssueItem.fromJson).toList(),
      _list(j['ratings']).map(RatingItem.fromJson).toList(),
    );
  }

  @override
  Future<void> adminClearIssue(String requestId) async {
    await _db.rpc<void>('admin_clear_issue', params: {'p_request': requestId});
    notifyListeners();
  }

  @override
  Future<AdminSettings> adminSettings() async =>
      AdminSettings.fromJson(_map(await _db.rpc<dynamic>('admin_settings')));

  @override
  Future<void> adminSaveSettings({
    required num commissionPercent,
    required String instapay,
    required String wallet,
  }) async {
    await _db.rpc<void>(
      'admin_save_settings',
      params: {
        'p_commission': commissionPercent,
        'p_instapay': instapay,
        'p_wallet': wallet,
      },
    );
    await _loadSettings();
    notifyListeners();
  }

  @override
  Future<int> adminLockOtherDevices() async =>
      await _db.rpc<int>('admin_lock_other_devices');
}
