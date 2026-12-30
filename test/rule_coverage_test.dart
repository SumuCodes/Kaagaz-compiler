import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/services/correction_planner.dart';
import 'package:kaagaz_compiler/services/rule_coverage.dart';
import 'package:kaagaz_compiler/services/rule_provenance.dart';
import 'package:kaagaz_compiler/services/rule_validation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'coverage audit reports existing illustrative coverage honestly',
    () async {
      const planner = CorrectionPlanner();
      final result = await planner.loadRulesWithDiagnostics();
      final report = const RuleCoverageService().audit(
        result.rules,
        result.diagnostics,
      );

      expect(
        report.states.singleWhere((item) => item.key == 'UP').status,
        RuleCoverageStatus.unverified,
      );
      expect(
        report.states.singleWhere((item) => item.key == 'BR').status,
        RuleCoverageStatus.unsupported,
      );
      expect(report.schemes.single.status, RuleCoverageStatus.unverified);
      expect(
        report.stateSchemeCombinations
            .singleWhere((item) => item.key == 'UP:PM-Kisan')
            .status,
        RuleCoverageStatus.unverified,
      );
      expect(
        report.fields.singleWhere((item) => item.key == 'name').status,
        RuleCoverageStatus.supported,
      );
      expect(
        report.fields.singleWhere((item) => item.key == 'surveyNumber').status,
        RuleCoverageStatus.unsupported,
      );
      expect(report.documentCombinations, isNotEmpty);
      expect(report.unsupportedStateSchemeCombinations, hasLength(35));
    },
  );

  test('coverage audit identifies missing and outdated provenance', () {
    final missing = PlannerAction(
      id: 'missing_source',
      description: 'Synthetic',
      descriptionHi: 'Synthetic',
      jurisdiction: 'UP',
      scheme: 'Synthetic',
      relevantDocument: 'Name',
      prerequisites: const [],
      office: 'Synthetic',
      officeHi: 'Synthetic',
      preparation: 'Synthetic',
      preparationHi: 'Synthetic',
      sourceUrl: '',
      verificationStatus: 'illustrative_demo',
      effectiveDate: null,
      lastVerified: null,
      priority: 1,
      sourceFreshness: RuleSourceFreshness.missingSource,
    );
    final outdated = PlannerAction(
      id: 'outdated_source',
      description: 'Synthetic',
      descriptionHi: 'Synthetic',
      jurisdiction: 'UP',
      scheme: 'Synthetic',
      relevantDocument: 'Name',
      prerequisites: const [],
      office: 'Synthetic',
      officeHi: 'Synthetic',
      preparation: 'Synthetic',
      preparationHi: 'Synthetic',
      sourceUrl: 'https://synthetic.invalid/source',
      verificationStatus: 'verified',
      effectiveDate: '2025-01-01',
      lastVerified: '2025-01-01',
      priority: 1,
      sourceName: 'Synthetic source',
      ruleVersion: '1.0',
      sourceFreshness: RuleSourceFreshness.verificationOutdated,
    );

    final report = const RuleCoverageService().audit([
      missing,
      outdated,
    ], const []);

    expect(report.missingSourceMetadata.map((item) => item.key), [
      'missing_source',
    ]);
    expect(report.outdatedSources.map((item) => item.key), ['outdated_source']);
  });

  test('coverage audit lists validation exclusions', () {
    const diagnostic = RuleDiagnostic(
      index: 2,
      ruleId: 'bad_rule',
      field: 'prerequisites',
      category: RuleDiagnosticCategory.missingPrerequisite,
      explanation: 'Missing prerequisite.',
      status: RuleDiagnosticStatus.quarantined,
    );
    final report = const RuleCoverageService().audit(const [], const [
      diagnostic,
    ]);

    expect(report.excludedRules.single.key, 'bad_rule');
  });
}
