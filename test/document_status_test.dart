import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/app/kaagaz_app.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpUntilReady(WidgetTester tester) async {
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

  testWidgets('marking a demo document unavailable persists its status', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'kaagaz_onboarding_complete_v1': true,
    });
    await tester.pumpWidget(const KaagazApp());
    await pumpUntilReady(tester);

    await tester.tap(find.text('Ramesh Kumar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review documents'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aadhaar'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget is DropdownButtonFormField<DocumentStatus>,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unavailable').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save case'));
    await tester.pumpAndSettle();

    expect(find.text('Unavailable'), findsOneWidget);
  });
}
