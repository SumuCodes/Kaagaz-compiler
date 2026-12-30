import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/app/kaagaz_app.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpUntilIdle(WidgetTester tester) async {
  for (var i = 0; i < 250; i++) {
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(find.byType(CircularProgressIndicator), findsNothing);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Action Plan supports system back and Home without losing case', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'kaagaz_onboarding_complete_v1': true,
    });
    await tester.pumpWidget(const KaagazApp());
    await pumpUntilIdle(tester);

    await tester.tap(find.text('Ramesh Kumar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('View action plan'));
    await pumpUntilIdle(tester);
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byTooltip('Home'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Review documents'), findsOneWidget);

    await tester.tap(find.text('View action plan'));
    await pumpUntilIdle(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Home'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Your overview'), findsOneWidget);
    expect(find.text('Ramesh Kumar'), findsWidgets);

    await tester.tap(find.text('Ramesh Kumar').first);
    await tester.pumpAndSettle();
    expect(find.text('Review documents'), findsOneWidget);
    expect(find.text('Ramesh Kumar'), findsWidgets);
  });
}
