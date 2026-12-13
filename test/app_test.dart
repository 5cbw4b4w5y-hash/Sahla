import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sahla/app.dart';
import 'package:sahla/backend/memory_backend.dart';
import 'package:sahla/data/vehicle_type.dart';
import 'package:sahla/services/update_checker.dart';

Future<void> signIn(WidgetTester tester, Key roleButton, String phone) async {
  await tester.tap(find.byKey(roleButton));
  await tester.pumpAndSettle();
  if (find.byKey(const Key('company')).evaluate().isNotEmpty) {
    await tester.enterText(find.byKey(const Key('company')), 'نايل ترافل');
  }
  await tester.enterText(find.byKey(const Key('name')), 'سامي');
  await tester.enterText(find.byKey(const Key('phone')), phone);
  await tester.tap(find.byKey(const Key('signIn')));
  await tester.pumpAndSettle();
}

void main() {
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
  });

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

  testWidgets('Neuer Fahrer ohne Fahrzeug bekommt einen Hinweis', (
    tester,
  ) async {
    await tester.pumpWidget(const SiyahaApp());
    await signIn(tester, const Key('providerButton'), '01198765432');
    expect(find.textContaining('لا توجد سيارة جاهزة'), findsOneWidget);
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

  test('MemoryBackend ohne Beispieldaten ist leer', () async {
    final b = MemoryBackend(withDemoData: false);
    expect(await b.vehiclesToReview(), isEmpty);
  });
}
