import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/correction_routes.dart';

void main() {
  const registry = CorrectionRouteRegistry();

  test(
    'address route is online only when Aadhaar is among compared records',
    () {
      final routes = registry.forComparison(
        field: 'address',
        documents: const [DocumentType.aadhaar, DocumentType.bankPassbook],
      );
      final aadhaar = routes.singleWhere(
        (route) => route.id.startsWith('aadhaar'),
      );
      expect(aadhaar.fixChannel, contains('online'));
      expect(aadhaar.destinationUrl, 'https://myaadhaar.uidai.gov.in/');
      expect(aadhaar.instructions, contains('If Aadhaar itself'));

      final withoutAadhaar = registry.forComparison(
        field: 'address',
        documents: const [DocumentType.khatauni, DocumentType.bankPassbook],
      );
      expect(
        withoutAadhaar.where((route) => route.id.startsWith('aadhaar')),
        isEmpty,
      );
    },
  );

  test(
    'Aadhaar name route points to centre locator, not online correction',
    () {
      final routes = registry.forComparison(
        field: 'name',
        documents: const [DocumentType.aadhaar, DocumentType.bankPassbook],
      );
      final centre = routes.singleWhere(
        (route) => route.id == 'aadhaar_demographic_centre',
      );
      expect(centre.fixChannel, contains('Centre'));
      expect(centre.destinationUrl, 'https://bhuvan.nrsc.gov.in/aadhaar/');
      expect(centre.instructions, contains('name, date-of-birth or gender'));
      expect(
        centre.disclaimer,
        contains('does not make Aadhaar authoritative'),
      );
    },
  );

  test('PM-Kisan route is a qualified scheme reference', () {
    final route = registry
        .forComparison(
          field: 'address',
          documents: const [DocumentType.aadhaar, DocumentType.khatauni],
        )
        .singleWhere((route) => route.id == 'pm_kisan_portal_reference');
    expect(route.destinationUrl, 'https://pmkisan.gov.in/');
    expect(
      route.instructions,
      contains('not a universal field-correction form'),
    );
    expect(route.scope, CorrectionRouteScope.scheme);
  });

  test('explicitly different scheme does not receive PM-Kisan guidance', () {
    final routes = registry.forComparison(
      field: 'address',
      documents: const [DocumentType.aadhaar, DocumentType.khatauni],
      scheme: 'Unrelated Scheme',
    );
    expect(
      routes.where((route) => route.id == 'pm_kisan_portal_reference'),
      isEmpty,
    );
  });

  test('state-specific route requires a matching state context', () {
    final route = CorrectionRoute(
      id: 'state-specific',
      field: 'name',
      category: 'identity',
      fixChannel: 'State authority',
      fixChannelHi: 'राज्य प्राधिकरण',
      instructions: '',
      instructionsHi: '',
      offlineFallback: '',
      offlineFallbackHi: '',
      sourceUrl: '',
      scope: CorrectionRouteScope.state,
      stateId: 'UP',
      disclaimer: '',
      disclaimerHi: '',
    );
    final registry = CorrectionRouteRegistry(routes: [route]);

    List<CorrectionRoute> routesFor(String? stateId) =>
        registry.allForComparison(
          field: 'name',
          documents: const [DocumentType.aadhaar, DocumentType.khatauni],
          stateId: stateId,
        );

    expect(routesFor(null), isEmpty);
    expect(routesFor('BR'), isEmpty);
    expect(routesFor('up'), hasLength(1));
  });

  test(
    'bank discrepancy routes to bank verification and scheme status only',
    () {
      final route = registry
          .forComparison(
            field: 'name',
            documents: const [DocumentType.bankPassbook, DocumentType.khatauni],
          )
          .singleWhere(
            (route) => route.id == 'bank_record_manual_verification',
          );
      expect(route.instructions, contains('directly with the bank'));
      expect(route.instructions, contains('does not correct bank records'));
      expect(route.destinationUrl, contains('beneficiarystatus'));
      expect(route.disclaimer, contains('No universal PFMS'));
    },
  );

  test('unknown fields get no route and no unverified URL is official', () {
    expect(
      registry.forComparison(
        field: 'surveyNumber',
        documents: const [DocumentType.khatauni, DocumentType.aadhaar],
      ),
      isEmpty,
    );
    final route = CorrectionRoute(
      id: 'unchecked',
      field: 'name',
      category: 'identity',
      fixChannel: 'manual',
      fixChannelHi: 'मैन्युअल',
      destinationUrl: 'https://example.invalid/',
      instructions: '',
      instructionsHi: '',
      offlineFallback: '',
      offlineFallbackHi: '',
      sourceUrl: '',
      verifiedOn: DateTime(2026, 12, 27),
      scope: CorrectionRouteScope.central,
      disclaimer: '',
      disclaimerHi: '',
    );
    expect(route.hasVerifiedDestination, isFalse);
  });

  test(
    'route guidance and verified date are available in English and Hindi',
    () {
      final route = registry
          .forComparison(
            field: 'address',
            documents: const [DocumentType.aadhaar],
          )
          .singleWhere((route) => route.id == 'aadhaar_address_online');
      expect(route.instructions, isNotEmpty);
      expect(route.instructionsHi.codeUnitAt(0), 0x092F);
      expect(route.verifiedOn, DateTime(2026, 12, 30));
    },
  );
}
