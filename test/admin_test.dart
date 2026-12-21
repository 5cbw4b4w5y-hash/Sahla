import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sahla/app.dart';
import 'package:sahla/backend/memory_backend.dart';
import 'package:sahla/models/app_user.dart';

Future<MemoryBackend> _admin(WidgetTester tester, {Size? size}) async {
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  final b = MemoryBackend();
  await b.signIn(role: UserRole.admin, name: 'شريف', phone: '01000000099');
  await tester.pumpWidget(SiyahaApp(backend: b));
  await tester.pumpAndSettle();
  return b;
}

void main() {
  testWidgets('Backoffice am Rechner: Seitenmenü mit allen Bereichen', (
    tester,
  ) async {
    await _admin(tester, size: const Size(1400, 900));
    expect(find.byKey(const Key('adminRail')), findsOneWidget);
    expect(find.text('للمتابعة'), findsOneWidget);
    for (final title in [
      'الطلبات والرحلات',
      'الشركات والسائقون',
      'التراخيص',
      'الشكاوى والتقييمات',
      'الإعدادات',
      'المراجعة',
      'المدفوعات',
    ]) {
      await tester.tap(find.text(title).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: title);
    }
  });

  testWidgets('Backoffice am Handy: Menü statt Seitenleiste', (tester) async {
    await _admin(tester, size: const Size(400, 850));
    expect(find.byKey(const Key('adminRail')), findsNothing);
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('adminDrawer')), findsOneWidget);
    await tester.tap(find.text('التراخيص').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('خلال 30 يوماً'), findsOneWidget);
  });

  testWidgets('Nutzer sperren: Anmeldung danach nicht mehr möglich', (
    tester,
  ) async {
    final b = await _admin(tester, size: const Size(1400, 1600));
    await tester.tap(find.text('الشركات والسائقون').first);
    await tester.pumpAndSettle();
    final user = (await b.adminUsers()).firstWhere(
      (u) => u.role == UserRole.driver,
    );
    await tester.tap(find.byKey(Key('block-${user.id}')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('blockReason')), 'تجربة');
    await tester.tap(find.byKey(const Key('blockConfirm')));
    await tester.pumpAndSettle();
    expect(find.text('محظور'), findsOneWidget);
    expect(b.blockedPhones[user.phone], 'تجربة');
    await b.signOut();
    expect(() => b.signInWithPhone(user.phone), throwsStateError);
  });

  testWidgets('Einstellungen speichern', (tester) async {
    final b = await _admin(tester, size: const Size(1400, 900));
    await tester.tap(find.text('الإعدادات').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('commission')), '10');
    await tester.enterText(find.byKey(const Key('wallet')), '01011112222');
    await tester.tap(find.byKey(const Key('saveSettings')));
    await tester.pumpAndSettle();
    final s = await b.adminSettings();
    expect(s.commissionPercent, 10);
    expect(s.wallet, '01011112222');
  });

  testWidgets('Abgelaufene Freigabe: erst wieder PIN', (tester) async {
    final b = MemoryBackend()..adminSessionValid = false;
    await b.signIn(role: UserRole.admin, name: 'شريف', phone: '01000000099');
    await tester.pumpWidget(SiyahaApp(backend: b));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('adminRenew')), findsOneWidget);
    expect(find.text('للمتابعة'), findsNothing);
  });
}
