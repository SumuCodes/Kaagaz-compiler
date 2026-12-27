import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/features/cases/location_fields.dart';
import 'package:kaagaz_compiler/l10n/generated/app_localizations.dart';
import 'package:kaagaz_compiler/models/location.dart';
import 'package:kaagaz_compiler/services/location_repository.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LocationCatalog catalog;

  setUpAll(() async {
    catalog = await const LocationRepository().load();
  });

  test('offline catalog includes all 36 states and districts', () {
    const unionTerritoryIds = {'AN', 'CH', 'DH', 'DL', 'JK', 'LA', 'LD', 'PY'};
    expect(catalog.states, hasLength(36));
    expect(catalog.totalDistricts, 782);
    expect(catalog.states.map((state) => state.id).toSet(), hasLength(36));
    expect(
      catalog.states
          .where((state) => unionTerritoryIds.contains(state.id))
          .map((state) => state.id)
          .toSet(),
      unionTerritoryIds,
    );
    expect(
      catalog.states.where((state) => !unionTerritoryIds.contains(state.id)),
      hasLength(28),
    );
    expect(catalog.states.every((state) => state.nameEn.isNotEmpty), isTrue);
    expect(catalog.states.every((state) => state.nameHi.isNotEmpty), isTrue);
    expect(catalog.states.every((state) => state.districts.isNotEmpty), isTrue);
  });

  test('unknown legacy state names do not silently become Uttar Pradesh', () {
    expect(LocationCatalog.stateIdForLegacyName('Uttar Pradesh'), 'UP');
    expect(LocationCatalog.stateIdForLegacyName('Unknown state'), isEmpty);
  });

  testWidgets('districts filter by state and changing state clears selection', (
    tester,
  ) async {
    final uttarPradesh = catalog.stateById('UP')!;
    final bihar = catalog.stateById('BR')!;
    String? selectedState = uttarPradesh.id;
    String? selectedDistrict = uttarPradesh.districtByName('Lucknow')!.id;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => LocationFields(
              states: catalog.states,
              stateId: selectedState,
              districtId: selectedDistrict,
              showErrors: true,
              onChanged: (selection) => setState(() {
                selectedState = selection.stateId;
                selectedDistrict = selection.districtId;
              }),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Lucknow'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('state-picker')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Bihar');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bihar').last);
    await tester.pumpAndSettle();

    expect(selectedState, bihar.id);
    expect(selectedDistrict, isNull);
    expect(find.text('Lucknow'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('district-picker')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Patna');
    await tester.pumpAndSettle();
    expect(find.text('Patna').last, findsOneWidget);
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.text('Lucknow'), findsNothing);
    await tester.tap(find.text('Patna').last);
    await tester.pumpAndSettle();

    expect(selectedDistrict, bihar.districtByName('Patna')!.id);
  });
}
