import '../data/vehicle_type.dart';
import 'app_user.dart';
import 'payment.dart';
import 'trip_request.dart';

/// Daten für das Backoffice (nur Verwaltung).

DateTime? _date(Object? v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

int _int(Object? v) => v == null ? 0 : num.parse(v.toString()).round();

/// Zahlen für die Übersicht.
class AdminOverview {
  const AdminOverview(this.values);

  factory AdminOverview.fromJson(Map<String, dynamic> j) =>
      AdminOverview({for (final e in j.entries) e.key: _int(e.value)});

  final Map<String, int> values;

  int operator [](String key) => values[key] ?? 0;

  /// Dinge, die die Verwaltung erledigen muss.
  int get todo =>
      this['vehicles_pending'] +
      this['chauffeurs_pending'] +
      this['payments_reported'] +
      this['issues_open'];
}

/// Eine Anfrage mit Buchung, Zahlung und Bewertung.
class AdminTrip {
  const AdminTrip({
    required this.id,
    required this.city,
    required this.from,
    required this.to,
    required this.pickupAt,
    required this.passengers,
    required this.vehicleType,
    required this.status,
    required this.customer,
    required this.customerPhone,
    required this.offers,
    this.driver,
    this.driverPhone,
    this.customerPrice,
    this.driverPrice,
    this.payment,
    this.paidOut = false,
    this.issue,
    this.stars,
  });

  factory AdminTrip.fromJson(Map<String, dynamic> j) => AdminTrip(
    id: j['id'] as String,
    city: j['city']?.toString() ?? '',
    from: j['from']?.toString() ?? '',
    to: j['to']?.toString() ?? '',
    pickupAt: _date(j['pickup_at']) ?? DateTime(2000),
    passengers: _int(j['passengers']),
    vehicleType: VehicleType.values
        .where((t) => t.name == j['class'])
        .firstOrNull,
    status: RequestStatus.values.byName(j['status'] as String),
    customer: j['customer']?.toString() ?? '',
    customerPhone: j['customer_phone']?.toString() ?? '',
    offers: _int(j['offers']),
    driver: j['driver'] as String?,
    driverPhone: j['driver_phone'] as String?,
    customerPrice: j['customer_price'] == null
        ? null
        : _int(j['customer_price']),
    driverPrice: j['driver_price'] == null ? null : _int(j['driver_price']),
    payment: j['payment'] == null
        ? null
        : PaymentStatus.values.byName(j['payment'] as String),
    paidOut: j['paid_out'] == true,
    issue: j['issue'] as String?,
    stars: j['stars'] == null ? null : _int(j['stars']),
  );

  final String id;
  final String city;
  final String from;
  final String to;
  final DateTime pickupAt;
  final int passengers;
  final VehicleType? vehicleType;
  final RequestStatus status;
  final String customer;
  final String customerPhone;
  final int offers;
  final String? driver;
  final String? driverPhone;
  final int? customerPrice;
  final int? driverPrice;
  final PaymentStatus? payment;
  final bool paidOut;
  final String? issue;
  final int? stars;
}

/// Agentur oder Anbieter.
class AdminUserRow {
  const AdminUserRow({
    required this.id,
    required this.role,
    required this.name,
    required this.phone,
    required this.createdAt,
    this.company,
    this.blocked = false,
    this.blockReason,
    this.requests = 0,
    this.vehicles = 0,
    this.trips = 0,
    this.rating,
    this.ratings = 0,
  });

  factory AdminUserRow.fromJson(Map<String, dynamic> j) => AdminUserRow(
    id: j['id'] as String,
    role: UserRole.values.byName(j['role'] as String),
    name: j['name']?.toString() ?? '',
    phone: j['phone']?.toString() ?? '',
    company: j['company'] as String?,
    createdAt: _date(j['created_at']) ?? DateTime(2000),
    blocked: j['blocked'] == true,
    blockReason: j['block_reason'] as String?,
    requests: _int(j['requests']),
    vehicles: _int(j['vehicles']),
    trips: _int(j['trips']),
    rating: j['rating'] == null ? null : num.parse('${j['rating']}').toDouble(),
    ratings: _int(j['ratings']),
  );

  final String id;
  final UserRole role;
  final String name;
  final String phone;
  final String? company;
  final DateTime createdAt;
  final bool blocked;
  final String? blockReason;
  final int requests;
  final int vehicles;
  final int trips;
  final double? rating;
  final int ratings;
}

/// Lizenz oder Führerschein, die bald abläuft.
class ExpiringItem {
  const ExpiringItem({
    required this.isVehicle,
    required this.id,
    required this.title,
    required this.expires,
    required this.owner,
    required this.ownerPhone,
  });

  factory ExpiringItem.fromJson(Map<String, dynamic> j) => ExpiringItem(
    isVehicle: j['kind'] == 'vehicle',
    id: j['id'] as String,
    title: j['title']?.toString() ?? '',
    expires: _date(j['expires']) ?? DateTime(2000),
    owner: j['owner']?.toString() ?? '',
    ownerPhone: j['owner_phone']?.toString() ?? '',
  );

  final bool isVehicle;
  final String id;
  final String title;
  final DateTime expires;
  final String owner;
  final String ownerPhone;
}

/// Gemeldetes Problem zu einer Fahrt.
class IssueItem {
  const IssueItem({
    required this.requestId,
    required this.text,
    required this.route,
    required this.customer,
    required this.customerPhone,
    required this.driver,
    required this.driverPhone,
    this.at,
    this.pickupAt,
    this.paidOut = false,
  });

  factory IssueItem.fromJson(Map<String, dynamic> j) => IssueItem(
    requestId: j['request_id'] as String,
    text: j['text']?.toString() ?? '',
    route: j['route']?.toString() ?? '',
    customer: j['customer']?.toString() ?? '',
    customerPhone: j['customer_phone']?.toString() ?? '',
    driver: j['driver']?.toString() ?? '',
    driverPhone: j['driver_phone']?.toString() ?? '',
    at: _date(j['at']),
    pickupAt: _date(j['pickup_at']),
    paidOut: j['paid_out'] == true,
  );

  final String requestId;
  final String text;
  final String route;
  final String customer;
  final String customerPhone;
  final String driver;
  final String driverPhone;
  final DateTime? at;
  final DateTime? pickupAt;
  final bool paidOut;
}

/// Bewertung einer Fahrt.
class RatingItem {
  const RatingItem({
    required this.stars,
    required this.route,
    required this.customer,
    required this.driver,
    this.comment,
    this.at,
  });

  factory RatingItem.fromJson(Map<String, dynamic> j) => RatingItem(
    stars: _int(j['stars']),
    route: j['route']?.toString() ?? '',
    customer: j['customer']?.toString() ?? '',
    driver: j['driver']?.toString() ?? '',
    comment: j['comment'] as String?,
    at: _date(j['at']),
  );

  final int stars;
  final String route;
  final String customer;
  final String driver;
  final String? comment;
  final DateTime? at;
}

/// Einstellungen, die die Verwaltung ändern darf.
class AdminSettings {
  const AdminSettings({
    required this.commissionPercent,
    this.instapay,
    this.wallet,
    this.requireCode = false,
    this.adminDevices = 1,
  });

  factory AdminSettings.fromJson(Map<String, dynamic> j) => AdminSettings(
    commissionPercent: num.parse('${j['commission_percent'] ?? 0}'),
    instapay: j['pay_instapay'] as String?,
    wallet: j['pay_wallet'] as String?,
    requireCode: j['require_code'] == true,
    adminDevices: _int(j['admin_devices']),
  );

  final num commissionPercent;
  final String? instapay;
  final String? wallet;
  final bool requireCode;
  final int adminDevices;
}
