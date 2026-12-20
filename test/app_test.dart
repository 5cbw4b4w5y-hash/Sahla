import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sahla/app.dart';
import 'package:sahla/backend/memory_backend.dart';
import 'package:sahla/models/app_user.dart';
import 'package:sahla/data/vehicle_type.dart';
import 'package:sahla/services/update_checker.dart';

Future<void> signIn(WidgetTester tester, Key roleButton, String phone) async {
  await tester.tap(find.byKey(roleButton));
  await tester.pumpAndSettle();
  if (find.byKey(const Key('nationalId')).evaluate().isNotEmpty) {
    await tester.enterText(
      find.byKey(const Key('nationalId')),
      '29001011234567',
    );
  }
  await tester.enterText(find.byKey(const Key('name')), 'سامي');
  await tester.enterText(find.byKey(const Key('phone')), phone);
  await tester.tap(find.byKey(const Key('signIn')));
  await tester.pumpAndSettle();
}

void main() {
  _offlineTest();
  testWidgets('App startet auf Arabisch von rechts nach links', (tester) async {
    await tester.pumpWidget(const SiyahaApp());

    expect(find.text('سياحة'), findsOneWidget);
    final context = tester.element(find.byKey(const Key('customerButton')));
    expect(Directionality.of(context), TextDirection.rtl);
  });

  testWidgets('Agentur meldet sich an und sieht Angebote mit Endpreis', (
    tester,
  ) async {
    await tester.pumpWidget(const SiyahaApp());
    await signIn(tester, const Key('customerButton'), '01012345678');

    expect(find.text('طلباتي'), findsOneWidget);
    expect(find.text('عروض: 2'), findsOneWidget);

    await tester.tap(find.text('عروض: 2'));
    await tester.pumpAndSettle();
    // 800 + 12 % = 896, 900 + 12 % = 1008
    expect(find.text('896 جنيه'), findsOneWidget);
    expect(find.text('1.008 جنيه'), findsOneWidget);

    // Auswählen, dann bezahlen und melden.
    await tester.tap(find.byKey(const Key('choose-demo-o2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
    expect(find.text('الدفع عبر إنستاباي'), findsOneWidget);
    await tester.tap(find.byKey(const Key('reportPayment')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmReport')));
    await tester.pumpAndSettle();
    expect(find.text('في انتظار التأكيد'), findsOneWidget);
  });

  testWidgets('Agentur bewertet eine vergangene Fahrt mit einem Tippen', (
    tester,
  ) async {
    await tester.pumpWidget(const SiyahaApp());
    await signIn(tester, const Key('customerButton'), '01012345678');

    await tester.scrollUntilVisible(find.text('كيف كانت الرحلة؟'), 200);
    await tester.tap(find.byKey(const Key('star-4')));
    await tester.pumpAndSettle();
    expect(find.text('تقييمك للرحلة'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsNWidgets(4));
  });

  testWidgets('Gebuchte Fahrt zeigt den Platz für die Live-Karte', (
    tester,
  ) async {
    await tester.pumpWidget(const SiyahaApp());
    await signIn(tester, const Key('customerButton'), '01012345678');
    await tester.scrollUntilVisible(find.text('كيف كانت الرحلة؟'), 200);
    await tester.tap(find.textContaining('وادي الملوك').first);
    await tester.pumpAndSettle();
    expect(find.text('مكان السيارة'), findsOneWidget);
    // Timer der Karte beenden.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Nach dem Abmelden: Anmelden mit der Nummer, Daten sind wieder da',
    (tester) async {
      await tester.pumpWidget(const SiyahaApp());
      await signIn(tester, const Key('customerButton'), '01012345678');
      expect(find.text('عروض: 2'), findsOneWidget);
      await tester.tap(find.byKey(const Key('accountMenu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تسجيل الخروج').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirmSignOut')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('haveAccount')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('loginPhone')),
        '01012345678',
      );
      await tester.tap(find.byKey(const Key('loginButton')));
      await tester.pumpAndSettle();
      expect(find.text('عروض: 2'), findsOneWidget);
    },
  );

  testWidgets('Falsche Handynummer wird abgelehnt', (tester) async {
    await tester.pumpWidget(const SiyahaApp());
    await tester.tap(find.byKey(const Key('providerButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name')), 'سامي');
    await tester.enterText(find.byKey(const Key('phone')), '12345');
    await tester.tap(find.byKey(const Key('signIn')));
    await tester.pumpAndSettle();
    expect(find.text('رقم موبايل مصري من 11 رقم'), findsOneWidget);
  });

  testWidgets('Agentur braucht keinen Firmennamen, Fahrer die ID-Nummer', (
    tester,
  ) async {
    await tester.pumpWidget(const SiyahaApp());
    await tester.tap(find.byKey(const Key('customerButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('company')), findsNothing);
    expect(find.byKey(const Key('nationalId')), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('providerButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name')), 'سامي');
    await tester.enterText(find.byKey(const Key('phone')), '01012345678');
    await tester.enterText(find.byKey(const Key('nationalId')), '123');
    await tester.tap(find.byKey(const Key('signIn')));
    await tester.pumpAndSettle();
    expect(find.text('الرقم القومي 14 رقم'), findsOneWidget);
  });

  testWidgets('Neuer Fahrer ohne Fahrzeug bekommt einen Hinweis', (
    tester,
  ) async {
    await tester.pumpWidget(const SiyahaApp());
    await signIn(tester, const Key('providerButton'), '01198765432');
    expect(find.textContaining('لا توجد سيارة جاهزة'), findsOneWidget);
  });

  testWidgets('Konto löschen: danach ist die Nummer unbekannt', (tester) async {
    await tester.pumpWidget(const SiyahaApp());
    await signIn(tester, const Key('providerButton'), '01155554444');
    await tester.tap(find.byKey(const Key('accountMenu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف الحساب'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmDelete')));
    await tester.pumpAndSettle();
    expect(find.text('تم حذف الحساب.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('haveAccount')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('loginPhone')), '01155554444');
    await tester.tap(find.byKey(const Key('loginButton')));
    await tester.pumpAndSettle();
    expect(find.textContaining('غير مسجل'), findsOneWidget);
  });

  testWidgets('Mit Code-Pflicht: erst nach richtigem WhatsApp-Code', (
    tester,
  ) async {
    final b = MemoryBackend()..requireCode = true;
    await tester.pumpWidget(SiyahaApp(backend: b));
    await signIn(tester, const Key('customerButton'), '01022223333');
    expect(find.text('تأكيد الرقم'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('otpCode')), '111111');
    await tester.tap(find.byKey(const Key('otpConfirm')));
    await tester.pumpAndSettle();
    expect(find.textContaining('غير صحيح'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('otpCode')), '123456');
    await tester.tap(find.byKey(const Key('otpConfirm')));
    await tester.pumpAndSettle();
    expect(b.currentUser?.phone, '01022223333');
    // Timer des Code-Bildschirms auslaufen lassen.
    await tester.pump(const Duration(seconds: 61));
  });

  testWidgets('Verwaltung nur mit PIN', (tester) async {
    final b = MemoryBackend();
    await tester.pumpWidget(SiyahaApp(backend: b));
    await tester.longPress(find.byKey(const Key('logo')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name')), 'شريف');
    await tester.enterText(find.byKey(const Key('phone')), '01000000099');
    await tester.tap(find.byKey(const Key('signIn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('adminPin')), '000000');
    await tester.tap(find.byKey(const Key('adminPinOk')));
    await tester.pumpAndSettle();
    expect(find.text('الرمز غير صحيح.'), findsOneWidget);
    expect(b.currentUser, isNull);
    await tester.tap(find.byKey(const Key('signIn')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('adminPin')), '123456');
    await tester.tap(find.byKey(const Key('adminPinOk')));
    await tester.pumpAndSettle();
    expect(b.currentUser?.role, UserRole.admin);
  });

  testWidgets('PIN: neue Nutzer wählen sie, Wiederanmeldung braucht sie', (
    tester,
  ) async {
    final b = MemoryBackend()..pinsActive = true;
    await tester.pumpWidget(SiyahaApp(backend: b));
    await signIn(tester, const Key('providerButton'), '01166667777');
    expect(find.text('رمز سري لحسابك'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('newPin')), '4321');
    await tester.enterText(find.byKey(const Key('newPinAgain')), '4321');
    await tester.tap(find.byKey(const Key('savePin')));
    await tester.pumpAndSettle();
    expect(b.pins['01166667777'], '4321');
    expect(find.text('رمز سري لحسابك'), findsNothing);

    await tester.tap(find.byKey(const Key('accountMenu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الخروج').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmSignOut')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('haveAccount')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('loginPhone')), '01166667777');
    await tester.tap(find.byKey(const Key('loginButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('userPin')), '1111');
    await tester.tap(find.byKey(const Key('userPinOk')));
    await tester.pumpAndSettle();
    expect(find.text('الرمز غير صحيح.'), findsOneWidget);
    expect(b.currentUser, isNull);
    await tester.tap(find.byKey(const Key('loginButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('userPin')), '4321');
    await tester.tap(find.byKey(const Key('userPinOk')));
    await tester.pumpAndSettle();
    expect(b.currentUser?.phone, '01166667777');
  });

  test('Passendes Fahrzeug für die Gruppengröße', () {
    expect(VehicleType.suggestFor(2), VehicleType.limousine);
    expect(VehicleType.suggestFor(3), VehicleType.familyVan);
    expect(VehicleType.suggestFor(8), VehicleType.van16);
    expect(VehicleType.suggestFor(10), VehicleType.minibus);
    expect(VehicleType.suggestFor(45), VehicleType.bus);
    expect(VehicleType.suggestFor(80), isNull);
  });

  test('Neue Version wird erkannt', () {
    expect(UpdateChecker.isNewer('{"build": 12}', 11), isTrue);
    expect(UpdateChecker.isNewer('{"build": 12}', 12), isFalse);
    expect(UpdateChecker.isNewer('{}', 1), isFalse);
  });

  testWidgets('Link aus WhatsApp öffnet die Fahrt in der App', (tester) async {
    await tester.pumpWidget(const SiyahaApp());
    await tester.pumpAndSettle();
    await tester.binding.handlePushRoute('/fahrt?t=demo-demo-r1');
    await tester.pumpAndSettle();
    expect(find.text('الرحلة'), findsOneWidget);
    expect(find.byKey(const Key('tripStart')), findsOneWidget);
  });

  test('MemoryBackend ohne Beispieldaten ist leer', () async {
    final b = MemoryBackend(withDemoData: false);
    expect(await b.vehiclesToReview(), isEmpty);
  });
}

/// Backend ohne Verbindung: Anmelden schlägt fehl.
class _OfflineBackend extends MemoryBackend {
  @override
  Future<AppUser> signIn({
    required UserRole role,
    required String name,
    required String phone,
    String? companyName,
    String? nationalId,
  }) => Future.error(Exception('no connection'));
}

void _offlineTest() {
  testWidgets('Ohne Verbindung zeigt Anmelden eine Meldung', (tester) async {
    await tester.pumpWidget(SiyahaApp(backend: _OfflineBackend()));
    await tester.tap(find.byKey(const Key('customerButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name')), 'فاطمة');
    await tester.enterText(find.byKey(const Key('phone')), '01123779453');
    await tester.tap(find.byKey(const Key('signIn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('signInError')), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('signIn'))).onPressed,
      isNotNull,
    );
  });
}
