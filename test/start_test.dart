import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahla/app.dart';
import 'package:sahla/start.dart';

void main() {
  late ValueNotifier<Widget> shown;

  // Ersatz für runApp: tauscht das gezeigte Widget aus.
  Future<void> prepare(WidgetTester tester) {
    shown = ValueNotifier(const SizedBox());
    return tester.pumpWidget(
      ValueListenableBuilder(valueListenable: shown, builder: (_, w, _) => w),
    );
  }

  testWidgets('Fehler beim Start: Meldung, Wiederholen öffnet die App', (
    tester,
  ) async {
    await prepare(tester);
    var tries = 0;
    await startApp(
      load: () async {
        if (++tries < 3) throw Exception('permission denied');
      },
      app: () => const SiyahaApp(),
      show: (w) => shown.value = w,
    );
    await tester.pumpAndSettle();
    expect(find.byType(StartProblem), findsOneWidget);

    // Zweiter Versuch scheitert auch: Knopf muss wieder gehen.
    await tester.tap(find.byKey(const Key('startRetry')));
    await tester.pumpAndSettle();
    expect(find.byType(StartProblem), findsOneWidget);

    await tester.tap(find.byKey(const Key('startRetry')));
    await tester.pumpAndSettle();
    expect(find.byType(StartProblem), findsNothing);
    expect(find.byKey(const Key('customerButton')), findsOneWidget);
  });

  testWidgets('Keine Antwort beim Start: Meldung nach Zeitlimit', (
    tester,
  ) async {
    await prepare(tester);
    unawaited(
      startApp(
        load: () => Completer<void>().future,
        app: () => const SiyahaApp(),
        show: (w) => shown.value = w,
      ),
    );
    await tester.pump(const Duration(seconds: 21));
    await tester.pump();
    expect(find.byType(StartProblem), findsOneWidget);
  });
}
