import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sahla/backend/memory_backend.dart';
import 'package:sahla/data/city.dart';
import 'package:sahla/data/service_kind.dart';
import 'package:sahla/data/vehicle_type.dart';
import 'package:sahla/models/app_user.dart';
import 'package:sahla/models/chauffeur.dart';
import 'package:sahla/models/offer.dart';
import 'package:sahla/models/payment.dart';
import 'package:sahla/models/trip_request.dart';
import 'package:sahla/models/vehicle.dart';

void main() {
  var now = DateTime(2027, 1, 10, 12);
  late MemoryBackend b;

  setUp(() {
    now = DateTime(2027, 1, 10, 12);
    b = MemoryBackend(clock: () => now, withDemoData: false);
  });

  Future<void> asDriver() =>
      b.signIn(role: UserRole.driver, name: 'أحمد', phone: '01000000010');
  Future<void> asCustomer() => b.signIn(
    role: UserRole.customer,
    name: 'مدحت',
    phone: '01000000011',
    companyName: 'نايل',
  );
  Future<void> asAdmin() =>
      b.signIn(role: UserRole.admin, name: 'شريف', phone: '01000000012');

  test('Provision: Kunde zahlt Fahrerpreis plus 12 Prozent', () {
    expect(customerPriceFor(1000), 1120);
    expect(customerPriceFor(850), 952);
  });

  test('Ablauf: Fahrzeug prüfen, Anfrage, Angebot, Auswahl', () async {
    await asDriver();
    await b.addVehicle(
      type: VehicleType.van16,
      model: 'تويوتا هايس',
      plate: 'ق ص ن 123',
      year: 2020,
      licenseExpires: DateTime(2027, 6, 30),
    );
    final vehicle = (await b.myVehicles()).single;
    expect(vehicle.stateOn(now), VehicleState.pending);

    await asCustomer();
    await b.createRequest(
      city: City.luxor,
      from: 'مطار الأقصر',
      to: 'فندق',
      pickupAt: DateTime(2027, 1, 12, 9),
      passengers: 6,
      vehicleType: VehicleType.van16,
    );

    // Noch nicht freigegeben: Fahrer sieht nichts.
    await asDriver();
    expect(await b.openRequestsForDriver(), isEmpty);

    // Fahrer fährt selbst, braucht aber einen geprüften Berufsführerschein.
    await b.addChauffeur(
      name: 'أحمد',
      phone: '01000000010',
      grade: LicenseGrade.third,
      licenseExpires: DateTime(2028, 1, 1),
      licensePhoto: Uint8List.fromList([1]),
      isSelf: true,
    );
    final self = (await b.myChauffeurs()).single;

    await asAdmin();
    await b.reviewVehicle(vehicle.id, approve: true);
    await b.reviewChauffeur(self.id, approve: true);

    await asDriver();
    final open = await b.openRequestsForDriver();
    expect(open, hasLength(1));
    await b.sendOffer(
      requestId: open.single.id,
      vehicleId: vehicle.id,
      chauffeurId: self.id,
      driverPrice: 1000,
    );
    // Nach dem Angebot verschwindet die Anfrage aus „الطلبات“.
    expect(await b.openRequestsForDriver(), isEmpty);

    await asCustomer();
    final request = (await b.myRequests()).single;
    final offer = (await b.offersFor(request.id)).single;
    expect(offer.customerPrice, 1120);
    await b.acceptOffer(offer.id);
    expect((await b.myRequests()).single.status, RequestStatus.booked);

    // Bezahlung: vor der Fahrt melden, Verwaltung bestätigt.
    var pay = (await b.paymentFor(request.id))!;
    expect(pay.status, PaymentStatus.due);
    expect(pay.amount, 1120);
    expect(pay.driverAmount, 1000);
    await b.reportPayment(
      request.id,
      method: PayMethod.instapay,
      reference: '123',
    );
    await asAdmin();
    expect(await b.openPayments(), hasLength(1));
    await b.confirmPayment(request.id);
    // Auszahlung an den Fahrer erst nach der Fahrt.
    await expectLater(b.markPaidOut(request.id), throwsStateError);
    await asCustomer();

    // Bewerten erst nach der Abholzeit, dann genau einmal.
    await expectLater(b.rateTrip(request.id, 5), throwsStateError);
    now = DateTime(2027, 1, 12, 18);
    await b.rateTrip(request.id, 4);
    expect(await b.myRatingFor(request.id), 4);
    await expectLater(b.rateTrip(request.id, 5), throwsStateError);

    await asAdmin();
    await b.markPaidOut(request.id);
    expect(await b.openPayments(), isEmpty);

    await asDriver();
    pay = (await b.paymentFor(request.id))!;
    expect(pay.paidOut, isTrue);
    final mine = await b.myDriverRating();
    expect(mine.average, 4);
    expect(mine.count, 1);
  });

  test(
    'Abgelaufene Lizenz sperrt das Fahrzeug bis zur neuen Prüfung',
    () async {
      await asDriver();
      await b.addVehicle(
        type: VehicleType.limousine,
        model: 'كيا سيراتو',
        plate: 'أ ب ج 1',
        year: 2022,
        licenseExpires: DateTime(2027, 1, 15),
      );
      final id = (await b.myVehicles()).single.id;
      await asAdmin();
      await b.reviewVehicle(id, approve: true);
      await asDriver();

      // Am Ablauftag noch gültig.
      now = DateTime(2027, 1, 15, 23);
      expect((await b.myVehicles()).single.stateOn(now), VehicleState.approved);

      // Einen Tag später gesperrt, Angebot nicht möglich.
      now = DateTime(2027, 1, 16, 8);
      expect((await b.myVehicles()).single.stateOn(now), VehicleState.frozen);
      expect(
        () => b.sendOffer(
          requestId: 'x',
          vehicleId: id,
          chauffeurId: 'y',
          driverPrice: 500,
        ),
        throwsStateError,
      );

      // Neue Lizenz: zurück in die Prüfung, nach Freigabe wieder aktiv.
      await b.renewLicense(id, DateTime(2028, 1, 15));
      expect((await b.myVehicles()).single.stateOn(now), VehicleState.pending);
      await asAdmin();
      expect(await b.vehiclesToReview(), hasLength(1));
      await b.reviewVehicle(id, approve: true);
      await asDriver();
      expect((await b.myVehicles()).single.stateOn(now), VehicleState.approved);
    },
  );

  test('Abgelehntes Fahrzeug behält den Grund', () async {
    await asDriver();
    await b.addVehicle(
      type: VehicleType.bus,
      model: 'يوتونج',
      plate: 'س ي 9',
      year: 2018,
      licenseExpires: DateTime(2027, 12, 31),
    );
    final id = (await b.myVehicles()).single.id;
    await asAdmin();
    await b.reviewVehicle(id, approve: false, reason: 'الصورة غير واضحة');
    await asDriver();
    final v = (await b.myVehicles()).single;
    expect(v.stateOn(now), VehicleState.rejected);
    expect(v.rejectReason, 'الصورة غير واضحة');
  });

  test(
    'Verwaltung setzt Lizenz auf gestern: Sperre, neue Lizenz mit Foto',
    () async {
      await asDriver();
      await b.addVehicle(
        type: VehicleType.limousine,
        model: 'تويوتا كورولا',
        plate: '1234',
        year: 2022,
        licenseExpires: DateTime(2027, 6, 30),
        licensePhoto: Uint8List.fromList([1, 2, 3]),
      );
      final v = (await b.myVehicles()).single;
      expect(v.licensePhoto, isNotNull);

      await asAdmin();
      await b.reviewVehicle(v.id, approve: true);
      await b.setLicenseExpiry(v.id, DateTime(2027, 1, 9));
      var all = await b.allVehicles();
      expect(all.single.stateOn(now), VehicleState.frozen);

      await asDriver();
      await b.renewLicense(
        v.id,
        DateTime(2028, 1, 9),
        licensePhoto: Uint8List.fromList([4, 5]),
      );
      final renewed = (await b.myVehicles()).single;
      expect(renewed.stateOn(now), VehicleState.pending);
      expect(await b.licensePhotoOf(renewed), [4, 5]);
    },
  );

  test('Führerscheinstufe passt zur Fahrzeugklasse', () {
    expect(LicenseGrade.private.allows(VehicleType.limousine), isFalse);
    expect(LicenseGrade.third.allows(VehicleType.van16), isTrue);
    expect(LicenseGrade.third.allows(VehicleType.minibus), isFalse);
    expect(LicenseGrade.second.allows(VehicleType.minibus), isTrue);
    expect(LicenseGrade.second.allows(VehicleType.bus), isFalse);
    expect(LicenseGrade.first.allows(VehicleType.bus), isTrue);
  });

  test(
    'Fahrer mit falscher Stufe oder abgelaufenem Führerschein darf nicht',
    () async {
      await asDriver();
      await b.addVehicle(
        type: VehicleType.minibus,
        model: 'تويوتا كوستر',
        plate: '55',
        year: 2023,
        licenseExpires: DateTime(2028, 1, 1),
      );
      await b.addChauffeur(
        name: 'سامي',
        phone: '01000000020',
        grade: LicenseGrade.third,
        licenseExpires: DateTime(2027, 2, 1),
        licensePhoto: Uint8List.fromList([1]),
      );
      final v = (await b.myVehicles()).single;
      final c = (await b.myChauffeurs()).single;
      await asAdmin();
      await b.reviewVehicle(v.id, approve: true);
      await b.reviewChauffeur(c.id, approve: true);
      await asDriver();
      final c2 = (await b.myChauffeurs()).single;
      expect(c2.canDrive(VehicleType.minibus, now), isFalse); // Stufe 3
      expect(c2.canDrive(VehicleType.van16, now), isTrue);
      expect(c2.canDrive(VehicleType.van16, DateTime(2027, 2, 2)), isFalse);
    },
  );

  test('Live-Karte: Link für den Fahrer, Position für die Agentur', () async {
    await asDriver();
    final link = await b.trackingLink('r1');
    expect(link, contains('fahrt.html?t='));
    final p = await b.tripPosition('r1');
    expect(p!.started, isFalse);
  });

  test('Auszahlung frei 24 Stunden nach Ende, außer bei Problem', () {
    final end = DateTime(2027, 1, 12, 18);
    final p = Payment(
      requestId: 'r',
      customerId: 'c',
      driverId: 'd',
      amount: 1000,
      driverAmount: 1000,
      status: PaymentStatus.confirmed,
      tripStartedAt: DateTime(2027, 1, 12, 9),
      tripEndedAt: end,
      routePoints: 120,
    );
    expect(p.readyForPayout(end.add(const Duration(hours: 23))), isFalse);
    expect(p.canReportIssue(end.add(const Duration(hours: 23))), isTrue);
    expect(p.readyForPayout(end.add(const Duration(hours: 24))), isTrue);
    expect(p.canReportIssue(end.add(const Duration(hours: 25))), isFalse);
    final withIssue = p.copyWith(issue: 'السائق تأخر');
    expect(withIssue.readyForPayout(end.add(const Duration(days: 3))), isFalse);
  });

  test('Anfrage für einen anderen Dienst braucht kein Fahrzeug', () async {
    await asCustomer();
    await b.createRequest(
      city: City.luxor,
      from: 'الكرنك',
      to: 'وادي الملوك',
      pickupAt: DateTime(2027, 1, 12, 9),
      passengers: 4,
      vehicleType: null,
      service: ServiceKind.guide,
    );
    final r = (await b.myRequests()).single;
    expect(r.service, ServiceKind.guide);
    expect(r.kindAr, 'مرشد سياحي');
    await asDriver();
    expect(await b.openRequestsForDriver(), isEmpty);
  });

  test('Telefon nach Zahlung, Tausch nur gleich oder größer', () async {
    await asDriver();
    Future<String> car(VehicleType t, DateTime expires) async {
      await b.addVehicle(
        type: t,
        model: t.name,
        plate: t.name,
        year: 2022,
        licenseExpires: expires,
        color: 'أبيض',
        ownerName: 'نايل ترانس',
        photos: [
          Uint8List.fromList([1]),
          Uint8List.fromList([2]),
        ],
      );
      return (await b.myVehicles()).last.id;
    }

    final limo = await car(VehicleType.limousine, DateTime(2028, 1, 1));
    final van = await car(VehicleType.van16, DateTime(2028, 1, 1));
    // Lizenz läuft vor dem Fahrttag ab.
    final old = await car(VehicleType.minibus, DateTime(2027, 1, 11));
    for (final (name, phone) in [
      ('محمود', '01100000001'),
      ('حسن', '01100000002'),
    ]) {
      await b.addChauffeur(
        name: name,
        phone: phone,
        grade: LicenseGrade.third,
        licenseExpires: DateTime(2028, 1, 1),
        licensePhoto: Uint8List.fromList([1]),
      );
    }
    final ch = await b.myChauffeurs();
    expect((await b.myVehicles()).first.photos, hasLength(2));

    await asAdmin();
    for (final v in [limo, van, old]) {
      await b.reviewVehicle(v, approve: true);
    }
    for (final c in ch) {
      await b.reviewChauffeur(c.id, approve: true);
    }

    await asCustomer();
    await b.createRequest(
      city: City.luxor,
      from: 'فندق',
      to: 'الكرنك',
      pickupAt: DateTime(2027, 1, 15, 9),
      passengers: 2,
      vehicleType: VehicleType.limousine,
    );
    final request = (await b.myRequests()).single;

    await asDriver();
    await b.sendOffer(
      requestId: request.id,
      vehicleId: limo,
      chauffeurId: ch[0].id,
      driverPrice: 800,
    );

    await asCustomer();
    final offer = (await b.offersFor(request.id)).single;
    expect(offer.vehiclePhotos, hasLength(2));
    await b.acceptOffer(offer.id);

    // Vor der Zahlung: keine Nummer.
    var contact = (await b.tripContact(request.id))!;
    expect(contact.paid, isFalse);
    expect(contact.chauffeurPhone, isEmpty);

    // Tausch: Grund Pflicht, kein Downgrade, Lizenz am Fahrttag gültig.
    await asDriver();
    await expectLater(
      b.changeOffer(
        request.id,
        vehicleId: van,
        chauffeurId: ch[1].id,
        reason: '',
      ),
      throwsStateError,
    );
    await expectLater(
      b.changeOffer(
        request.id,
        vehicleId: old,
        chauffeurId: ch[1].id,
        reason: 'x',
      ),
      throwsStateError,
    );
    await b.changeOffer(
      request.id,
      vehicleId: van,
      chauffeurId: ch[1].id,
      reason: 'عطل في السيارة',
    );
    await expectLater(
      b.changeOffer(
        request.id,
        vehicleId: limo,
        chauffeurId: ch[0].id,
        reason: 'x',
      ),
      throwsStateError,
    );

    await asCustomer();
    await b.reportPayment(request.id, method: PayMethod.instapay);
    expect((await b.tripContact(request.id))!.paid, isFalse);
    await asAdmin();
    await b.confirmPayment(request.id);

    await asCustomer();
    contact = (await b.tripContact(request.id))!;
    expect(contact.paid, isTrue);
    expect(contact.chauffeurName, 'حسن');
    expect(contact.chauffeurPhone, '01100000002');
    expect(contact.plate, 'van16');
    expect(contact.lastChangeReason, 'عطل في السيارة');

    await asDriver();
    contact = (await b.tripContact(request.id))!;
    expect(contact.customerPhone, '01000000011');
  });
}
