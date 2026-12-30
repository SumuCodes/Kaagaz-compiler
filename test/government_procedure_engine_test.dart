import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/models/government_procedure.dart';
import 'package:kaagaz_compiler/services/correction_routes.dart';
import 'package:kaagaz_compiler/services/government_procedure_engine.dart';
import 'package:kaagaz_compiler/services/mismatch_detector.dart';

void main() {
  test('procedure guidance retains the route Hindi text', () {
    const comparison = FieldComparison(
      field: 'address',
      leftDocument: DocumentType.aadhaar,
      rightDocument: DocumentType.khatauni,
      leftValue: 'Synthetic address A',
      rightValue: 'Synthetic address B',
      category: MatchCategory.discrepancy,
      explanation: 'Synthetic fixture.',
      similarity: 0.4,
      stateId: 'UP',
      scheme: 'PM-Kisan',
    );
    final engine = GovernmentProcedureEngine(
      routeRegistry: const CorrectionRouteRegistry(),
      freshnessPolicy: RouteFreshnessPolicy(
        referenceTime: DateTime(2026, 12, 30),
      ),
    );

    final procedure = engine
        .proceduresForComparison(comparison)
        .singleWhere((value) => value.id == 'pm_kisan_portal_reference');

    expect(procedure.titleHi, isNotEmpty);
    expect(procedure.descriptionHi, contains('PM-Kisan'));
    expect(procedure.offlineAlternativeHi, isNotEmpty);
    expect(procedure.warningsHi, hasLength(1));
    expect(procedure.steps, hasLength(4));
  });

  test(
    'PM-Kisan guide uses verified portal handoff without claiming integration',
    () {
      const engine = GovernmentProcedureEngine();

      final guide = engine.applicationGuideForScheme('PM-Kisan');

      expect(guide, isNotNull);
      expect(guide!.sourceName, 'PM-Kisan');
      expect(guide.link?.canOpen, isTrue);
      expect(
        guide.additionalLinks.single.type,
        OfficialLinkType.statusTracking,
      );
      expect(guide.additionalLinks.single.canOpen, isTrue);
      expect(guide.steps, isNotEmpty);
      expect(
        guide.description,
        contains('does not decide eligibility, submit an application'),
      );
      final generalGuide = engine.applicationGuideForScheme('Unlisted scheme');
      expect(generalGuide, isNotNull);
      expect(generalGuide!.link, isNull);
      expect(
        generalGuide.sourceVerification,
        ProcedureVerificationStatus.illustrative,
      );
      expect(generalGuide.steps, hasLength(4));
    },
  );
}
