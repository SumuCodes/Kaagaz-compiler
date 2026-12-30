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

  testWidgets('Hindi selection updates the app and persists after restart', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KaagazApp());
    await pumpUntilIdle(tester);

    await tester.tap(find.text('हिन्दी'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('दस्तावेज़ों की जानकारी में अंतर समझें'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('आगे बढ़ें'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('आगे बढ़ें'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('आपकी जानकारी'), findsOneWidget);
    expect(find.text('सेटिंग्स'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(const KaagazApp());
    await pumpUntilIdle(tester);
    expect(find.text('आपकी जानकारी'), findsOneWidget);
    expect(find.text('सेटिंग्स'), findsOneWidget);
  });
}
