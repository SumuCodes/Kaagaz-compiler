import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/app/app_controller.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/case_repository.dart';
import 'package:kaagaz_compiler/services/correction_planner.dart';
import 'package:kaagaz_compiler/services/mismatch_detector.dart';
import 'package:kaagaz_compiler/services/rule_validation.dart';
import 'package:shared_preferences/shared_preferences.dart';

PlannerAction _rule(
  String id, {
  List<String> prerequisites = const [],
  String jurisdiction = 'UP',
  String scheme = 'PM-Kisan',
  int priority = 1,
}) => PlannerAction(
  id: id,
  description: 'Synthetic rule $id',
  descriptionHi: 'सिंथेटिक नियम $id',
  jurisdiction: jurisdiction,
  scheme: scheme,
  relevantDocument: 'Synthetic document',
  prerequisites: prerequisites,
  office: 'Synthetic office',
  officeHi: 'सिंथेटिक कार्यालय',
  preparation: 'Synthetic preparation',
  preparationHi: 'सिंथेटिक तैयारी',
  sourceUrl: 'https://synthetic.invalid/$id',
  verificationStatus: 'synthetic_fixture',
  effectiveDate: null,
  lastVerified: null,
  priority: priority,
);

BeneficiaryCase _syntheticCase({
  String stateId = 'UP',
  String scheme = 'PM-Kisan',
}) => BeneficiaryCase(
  id: 'phase-3-e2e',
  beneficiaryName: 'Synthetic Beneficiary',
  district: 'Synthetic District',
  stateId: stateId,
  state: stateId == 'UP' ? 'Uttar Pradesh' : 'Bihar',
  scheme: scheme,
  createdAt: DateTime(2026),
  documents: const {
    DocumentType.aadhaar: DocumentRecord(
      type: DocumentType.aadhaar,
      name: 'Ramesh Kumar',
      fatherName: 'Mohan Kumar',
      address: 'Lucknow',
    ),
    DocumentType.bankPassbook: DocumentRecord(
      type: DocumentType.bankPassbook,
      name: 'Ramesh K.',
      fatherName: 'Mohan Singh',
      address: 'Lucknow Cantt',
    ),
  },
);

List<PlannerAction> _plan(List<PlannerAction> rules, BeneficiaryCase item) {
  final comparisons = const MismatchDetector().compareCase(item);
  final needsVerification = comparisons
      .where((comparison) {
        if (!comparison.needsAttention) return false;
        final review = item.mismatchReviews[comparison.reviewKey];
        return review == null ||
            (!review.isStale &&
                (review.decision == MismatchDecision.unresolved ||
                    review.decision == MismatchDecision.needsVerification));
      })
      .map((comparison) => comparison.reviewKey)
      .toSet();
  return CorrectionPlanner().forCase(
    rules,
    comparisons,
    needsVerificationKeys: needsVerification,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'case context produces multiple mismatches and prerequisite chains',
    () async {
      SharedPreferences.setMockInitialValues({});
      final rules = [
        _rule('root'),
        _rule('dependent', prerequisites: ['root']),
      ];
      final controller = AppController(
        repository: CaseRepository(),
        correctionRulesLoader: () async => rules,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await controller.saveCase(_syntheticCase());
      final item = controller.caseById('phase-3-e2e');
      final comparisons = const MismatchDetector().compareCase(item);

      expect(
        comparisons.where((comparison) => comparison.needsAttention),
        hasLength(3),
      );
      final plan = _plan(rules, item);
      expect(plan, hasLength(6));
      expect(
        plan
            .firstWhere(
              (action) => action.applicableRuleIds.single == 'dependent',
            )
            .prerequisites,
        isNotEmpty,
      );
      expect(
        plan.map((action) => action.descriptionHi),
        everyElement(isNotEmpty),
      );

      final repeated = _plan(rules, item);
      expect(
        repeated.map((action) => action.id),
        plan.map((action) => action.id),
      );

      await controller.reconcileMismatchReviews(item.id, comparisons);
      final refreshed = _plan(rules, controller.caseById(item.id));
      expect(refreshed, hasLength(6));
    },
  );

  test('multiple user decisions remove or retain generated plans', () async {
    SharedPreferences.setMockInitialValues({});
    final rules = [_rule('root')];
    final controller = AppController(
      repository: CaseRepository(),
      correctionRulesLoader: () async => rules,
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    await controller.saveCase(_syntheticCase());
    var item = controller.caseById('phase-3-e2e');
    var comparisons = const MismatchDetector().compareCase(item);
    await controller.reconcileMismatchReviews(item.id, comparisons);
    final plan = _plan(rules, controller.caseById(item.id));
    expect(plan, hasLength(3));
    await controller.setActionCompleted(item.id, plan.first, true, plan);

    await controller.setMismatchReview(
      item.id,
      comparisons.first.reviewKey,
      MismatchDecision.dismiss,
      'Synthetic dismissal',
    );
    item = controller.caseById(item.id);
    final remaining = _plan(rules, item);
    expect(remaining, hasLength(2));
    expect(
      item.mismatchReviews[comparisons.first.reviewKey]!.note,
      'Synthetic dismissal',
    );
    expect(item.completedActionIds, isNot(contains(plan.first.id)));
    expect(item.historicalCompletedActionIds, contains(plan.first.id));

    await controller.setMismatchReview(
      item.id,
      comparisons.last.reviewKey,
      MismatchDecision.acceptVariation,
      'Synthetic accepted variation',
    );
    item = controller.caseById(item.id);
    expect(
      item.mismatchReviews[comparisons.last.reviewKey]!.decision,
      MismatchDecision.acceptVariation,
    );
  });

  test(
    'malformed and isolated invalid rules never generate into valid plans',
    () async {
      const validation = RuleValidationService();
      final validJson = {
        'id': 'valid_synthetic',
        'jurisdiction': 'UP',
        'scheme': 'PM-Kisan',
        'relevant_document': 'Synthetic document',
        'description': 'Synthetic',
        'description_hi': 'सिंथेटिक',
        'prerequisites': <String>[],
        'office': 'Synthetic',
        'office_hi': 'सिंथेटिक',
        'preparation': 'Synthetic',
        'preparation_hi': 'सिंथेटिक',
        'source_url': 'https://synthetic.invalid/source',
        'effective_date': null,
        'last_verified': null,
        'verification_status': 'synthetic_fixture',
        'priority': 1,
      };
      final malformedJson = Map<String, Object?>.from(validJson)
        ..['id'] = 'malformed'
        ..['prerequisites'] = 'not-an-array';

      final result = validation.validateEntries([validJson, malformedJson]);
      expect(result.rules.map((rule) => rule.id), ['valid_synthetic']);
      expect(
        result.diagnostics.any(
          (diagnostic) =>
              diagnostic.status == RuleDiagnosticStatus.quarantined &&
              diagnostic.ruleId == 'malformed',
        ),
        isTrue,
      );

      final comparison = const MismatchDetector().compareValues(
        field: 'name',
        leftDocument: DocumentType.aadhaar,
        rightDocument: DocumentType.bankPassbook,
        leftValue: 'Ramesh Kumar',
        rightValue: 'Ramesh K.',
        stateId: 'UP',
        scheme: 'PM-Kisan',
      );
      final actions = CorrectionPlanner().forCase(
        result.rules,
        [comparison],
        needsVerificationKeys: {comparison.reviewKey},
      );
      expect(actions, hasLength(1));
      expect(actions.single.applicableRuleIds, ['valid_synthetic']);
    },
  );

  test(
    'unsupported context preserves manual fallback and bundled assets work',
    () async {
      final unsupported = _plan([
        _rule('valid_synthetic'),
      ], _syntheticCase(stateId: 'BR', scheme: 'Other'));
      expect(unsupported, isNotEmpty);
      expect(
        unsupported.every((action) => action.applicableRuleIds.isEmpty),
        isTrue,
      );
      expect(
        unsupported.every(
          (action) =>
              action.manualFallback!.toLowerCase().contains('pause and verify'),
        ),
        isTrue,
      );

      const planner = CorrectionPlanner();
      final bundled = await planner.loadRulesWithDiagnostics();
      expect(bundled.rules, hasLength(3));
      expect(
        bundled.rules.every((rule) => rule.descriptionHi.isNotEmpty),
        isTrue,
      );
    },
  );

  test(
    'representative synthetic rule validation and small plan performance',
    () {
      final smallRules = [_rule('small_root'), _rule('small_dependent')];
      final comparison = const MismatchDetector().compareValues(
        field: 'name',
        leftDocument: DocumentType.aadhaar,
        rightDocument: DocumentType.bankPassbook,
        leftValue: 'Ramesh Kumar',
        rightValue: 'Ramesh K.',
        stateId: 'UP',
        scheme: 'PM-Kisan',
      );

      final smallStopwatch = Stopwatch()..start();
      final smallPlan = CorrectionPlanner().forCase(
        smallRules,
        [comparison],
        needsVerificationKeys: {comparison.reviewKey},
      );
      smallStopwatch.stop();
      expect(smallPlan, hasLength(2));
      final largeJson = jsonEncode([
        for (var index = 0; index < 2; index++)
          {
            'id': 'json_$index',
            'jurisdiction': 'UP',
            'scheme': 'PM-Kisan',
            'relevant_document': 'Synthetic',
            'description': 'Synthetic',
            'description_hi': 'सिंथेटिक',
            'prerequisites': index == 0 ? <String>[] : <String>['json_0'],
            'office': 'Synthetic',
            'office_hi': 'सिंथेटिक',
            'preparation': 'Synthetic',
            'preparation_hi': 'सिंथेटिक',
            'source_url': 'https://synthetic.invalid/json_$index',
            'effective_date': null,
            'last_verified': null,
            'verification_status': 'synthetic_fixture',
            'priority': index,
          },
      ]);
      final validationStopwatch = Stopwatch()..start();
      final loadResult = const RuleValidationService().validateEntries(
        jsonDecode(largeJson) as List<dynamic>,
      );
      validationStopwatch.stop();
      expect(loadResult.rules, hasLength(2));
    },
  );
}
