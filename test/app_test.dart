import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sahla/app.dart';
import 'package:sahla/data/vehicle_type.dart';
import 'package:sahla/services/update_checker.dart';

void main() {
  testWidgets('App startet auf Arabisch von rechts nach links', (tester) async {
    await tester.pumpWidget(const SiyahaApp());

    expect(find.text('سياحة'), findsOneWidget);
    final context = tester.element(find.byKey(const Key('customerButton')));
    expect(Directionality.of(context), TextDirection.rtl);
  });

  testWidgets('Knopf für Tour Operator öffnet die Buchungsseite', (
    tester,
  ) async {
    await tester.pumpWidget(const SiyahaApp());
    await tester.tap(find.byKey(const Key('customerButton')));
    await tester.pumpAndSettle();

    expect(find.text('حجز رحلة'), findsOneWidget);
    expect(find.text('الأقصر'), findsOneWidget);
  });

  testWidgets('Knopf für Anbieter öffnet die Auftragsseite', (tester) async {
    await tester.pumpWidget(const SiyahaApp());
    await tester.tap(find.byKey(const Key('providerButton')));
    await tester.pumpAndSettle();

    expect(find.text('طلبات جديدة'), findsOneWidget);
  });

  test('Passendes Fahrzeug für die Gruppengröße', () {
    expect(VehicleType.suggestFor(2), VehicleType.limousine);
    expect(VehicleType.suggestFor(3), VehicleType.van16);
    expect(VehicleType.suggestFor(8), VehicleType.van16);
    expect(VehicleType.suggestFor(10), VehicleType.minibus);
    expect(VehicleType.suggestFor(20), VehicleType.minibus);
    expect(VehicleType.suggestFor(45), VehicleType.bus);
    expect(VehicleType.suggestFor(80), isNull);
  });

  test('Neue Version wird erkannt', () {
    expect(UpdateChecker.isNewer('{"build": 12}', 11), isTrue);
    expect(UpdateChecker.isNewer('{"build": 12}', 12), isFalse);
    expect(UpdateChecker.isNewer('{}', 1), isFalse);
  });
}
