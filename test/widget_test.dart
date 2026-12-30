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

  testWidgets('onboarding continues to the demo dashboard', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KaagazApp());
    await pumpUntilIdle(tester);

    expect(
      find.text('Make document differences easier to understand'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Continue'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Your overview'), findsOneWidget);
    expect(find.text('Ramesh Kumar'), findsWidgets);
    expect(find.text('DEMO DATA'), findsOneWidget);
  });
}
