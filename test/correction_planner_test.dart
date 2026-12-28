import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/correction_planner.dart';
import 'package:kaagaz_compiler/services/correction_routes.dart';
import 'package:kaagaz_compiler/services/mismatch_detector.dart';

PlannerAction _action(
  String id, {
  List<String> prerequisites = const [],
  int priority = 1,
  String jurisdiction = 'Uttar Pradesh',
  String scheme = 'PM-Kisan',
}) {
  return PlannerAction(
    id: id,
    description: id,
    descriptionHi: id,
    jurisdiction: jurisdiction,
    scheme: scheme,
    relevantDocument: 'Name',
    prerequisites: prerequisites,
    office: 'Authority',
    officeHi: 'Authority',
    preparation: 'Ask requirements',
    preparationHi: 'Ask requirements',
    sourceUrl: 'https://pmkisan.gov.in/',
    verificationStatus: 'illustrative_demo',
    effectiveDate: null,
    lastVerified: null,
    priority: priority,
  );
}

FieldComparison _nameComparison() => const MismatchDetector().compareValues(
  field: 'name',
  leftDocument: DocumentType.aadhaar,
  rightDocument: DocumentType.bankPassbook,
  leftValue: 'Ramesh Kumar',
  rightValue: 'Ramesh K.',
  stateId: 'UP',
  scheme: 'PM-Kisan',
);

PlannerAction _syntheticRule(
  String id, {
  required int priority,
  required String sourcePath,
  List<String> prerequisites = const [],
  String jurisdiction = 'SYNTHETIC-STATE',
  String scheme = 'SYNTHETIC-SCHEME',
}) {
  return PlannerAction(
    id: id,
    description: 'SYNTHETIC TEST ONLY: $id',
    descriptionHi: 'SYNTHETIC TEST ONLY: $id',
    jurisdiction: jurisdiction,
    scheme: scheme,
    relevantDocument: 'Synthetic record for $id',
    prerequisites: prerequisites,
    office: 'Synthetic test office for $id',
    officeHi: 'Synthetic test office for $id',
    preparation: 'Synthetic test instruction for $id',
    preparationHi: 'Synthetic test instruction for $id',
    sourceUrl: 'https://synthetic.invalid/$sourcePath',
    verificationStatus: 'synthetic_fixture',
    effectiveDate: 'synthetic-effective-$id',
    lastVerified: 'synthetic-verified-$id',
    priority: priority,
  );
}

CorrectionRoute _syntheticRoute() => CorrectionRoute(
  id: 'synthetic_route_fixture',
  field: 'name',
  category: 'synthetic_test_only',
  fixChannel: 'Synthetic test route only',
  fixChannelHi: 'Synthetic test route only',
  destinationUrl: 'https://synthetic.invalid/destination',
  instructions: 'Synthetic test instruction only',
  instructionsHi: 'Synthetic test instruction only',
  offlineFallback: 'Synthetic test fallback only',
  offlineFallbackHi: 'Synthetic test fallback only',
  sourceUrl: 'https://synthetic.invalid/source',
  verifiedOn: DateTime(2026, 1, 2),
  scope: CorrectionRouteScope.central,
  disclaimer: 'Synthetic fixture; not a real route.',
  disclaimerHi: 'Synthetic fixture; not a real route.',
);

FieldComparison _syntheticComparison({
  String stateId = 'SYNTHETIC-STATE',
  String scheme = 'SYNTHETIC-SCHEME',
}) => const MismatchDetector().compareValues(
  field: 'name',
  leftDocument: DocumentType.khatauni,
  rightDocument: DocumentType.aadhaar,
  leftValue: 'Synthetic Person A',
  rightValue: 'Synthetic Person B',
  stateId: stateId,
  scheme: scheme,
);

String _expectedMismatchActionId(String reviewKey) {
  var hash = 0x811c9dc5;
  for (final byte in reviewKey.codeUnits) {
    hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
  }
  return 'mismatch_${hash.toRadixString(16).padLeft(8, '0')}';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const planner = CorrectionPlanner();
  late List<PlannerAction> existingRules;

  setUpAll(() async {
    existingRules = await planner.loadRules();
  });

  test('selects the existing rules for Uttar Pradesh and PM-Kisan', () {
    final selected = planner.rulesForCase(
      existingRules,
      stateId: 'UP',
      scheme: 'PM-Kisan',
    );

    expect(selected.map((rule) => rule.id), [
      'review_records',
      'confirm_authority',
      'follow_official_process',
    ]);
  });

  test('does not select Uttar Pradesh rules for another state', () {
    expect(
      planner.rulesForCase(existingRules, stateId: 'BR', scheme: 'PM-Kisan'),
      isEmpty,
    );
  });

  test('does not select PM-Kisan rules for another scheme', () {
    expect(
      planner.rulesForCase(
        existingRules,
        stateId: 'UP',
        scheme: 'Other scheme',
      ),
      isEmpty,
    );
  });

  test('missing state or scheme does not match any rule', () {
    expect(
      planner.rulesForCase(existingRules, stateId: null, scheme: 'PM-Kisan'),
      isEmpty,
    );
    expect(
      planner.rulesForCase(existingRules, stateId: 'UP', scheme: null),
      isEmpty,
    );
  });

  test('selection excludes rules with dependencies in another state', () {
    final rules = [
      _action('in_scope'),
      _action('other_state', jurisdiction: 'Bihar'),
      _action('dependent', prerequisites: ['other_state']),
    ];

    final selected = planner.rulesForCase(
      rules,
      stateId: 'UP',
      scheme: 'PM-Kisan',
    );

    expect(selected.map((rule) => rule.id), ['in_scope']);
  });

  test('comparison planning retains actual case state and scheme context', () {
    final comparisons = const MismatchDetector().compareCase(
      BeneficiaryCase(
        id: 'case-bihar',
        beneficiaryName: 'Ramesh Kumar',
        district: 'Patna',
        state: 'Bihar',
        stateId: 'BR',
        scheme: 'PM-Kisan',
        createdAt: DateTime(2026),
        documents: const {
          DocumentType.aadhaar: DocumentRecord(
            type: DocumentType.aadhaar,
            name: 'Ramesh Kumar',
          ),
          DocumentType.bankPassbook: DocumentRecord(
            type: DocumentType.bankPassbook,
            name: 'Ramesh K.',
          ),
        },
      ),
    );

    expect(comparisons, hasLength(1));
    expect(comparisons.single.stateId, 'BR');
    expect(comparisons.single.scheme, 'PM-Kisan');
    final action = planner
        .forCase(
          existingRules,
          comparisons,
          needsVerificationKeys: {comparisons.single.reviewKey},
        )
        .single;
    expect(action.applicableRuleIds, isEmpty);
    expect(action.routes, isEmpty);
  });

  test('matched rules supply generated action descriptions and metadata', () {
    final comparison = _nameComparison();
    final actions = planner.forCase(
      existingRules,
      [comparison],
      needsVerificationKeys: {comparison.reviewKey},
    );

    expect(actions, hasLength(3));
    expect(actions.map((action) => action.applicableRuleIds.single), [
      'review_records',
      'confirm_authority',
      'follow_official_process',
    ]);
    expect(actions.first.description, existingRules.first.description);
    expect(
      actions.first.description,
      isNot(contains('Review this difference')),
    );
    expect(actions.first.sourceUrl, 'https://pmkisan.gov.in/');
    expect(actions.first.verificationStatus, 'illustrative_demo');
    expect(actions.first.effectiveDate, isNull);
    expect(actions.first.lastVerified, isNull);
  });

  test('matched rule instructions include its relevant records', () {
    final comparison = _nameComparison();
    final action = planner
        .forCase(
          existingRules,
          [comparison],
          needsVerificationKeys: {comparison.reviewKey},
        )
        .first;

    expect(
      action.preparation,
      contains('Relevant records to review: Aadhaar, bank passbook, Khatauni.'),
    );
    expect(action.preparation, contains(existingRules.first.preparation));
    expect(action.preparation, contains('Illustrative demo guidance only'));
    expect(action.office, startsWith('Illustrative demo only:'));
  });

  test(
    'matched rule dependencies are mapped and ordered in generated actions',
    () {
      final comparison = _nameComparison();
      final actions = planner.forCase(
        existingRules,
        [comparison],
        needsVerificationKeys: {comparison.reviewKey},
      );

      expect(actions.map((action) => action.priority), [1, 2, 3]);
      expect(actions[0].prerequisites, isEmpty);
      expect(actions[1].prerequisites, [actions[0].id]);
      expect(actions[2].prerequisites, [actions[1].id]);
    },
  );

  test(
    'multiple rules preserve stable progress and attach route guidance once',
    () {
      final comparison = _nameComparison();
      final notes = {
        comparison.reviewKey: 'Checked the spelling with beneficiary',
      };
      final firstPlan = planner.forCase(
        existingRules,
        [comparison],
        needsVerificationKeys: {comparison.reviewKey},
        notesByComparison: notes,
      );
      final refreshedPlan = planner.forCase(
        existingRules,
        [comparison],
        needsVerificationKeys: {comparison.reviewKey},
        notesByComparison: notes,
      );

      expect(
        refreshedPlan.map((action) => action.id),
        firstPlan.map((action) => action.id),
      );
      expect(refreshedPlan.first.reviewNote, notes[comparison.reviewKey]);
      final completedIds = {firstPlan.first.id, firstPlan[1].id};
      expect(
        refreshedPlan.where((action) => completedIds.contains(action.id)),
        hasLength(2),
      );
      final attachedRoutes = refreshedPlan.expand((action) => action.routes);
      expect(attachedRoutes.map((route) => route.id), [
        'aadhaar_demographic_centre',
        'bank_record_manual_verification',
        'pm_kisan_portal_reference',
      ]);
      expect(
        attachedRoutes.every((route) => route.disclaimer.isNotEmpty),
        isTrue,
      );
    },
  );

  test(
    'synthetic rules generate ordered actions with isolated route metadata',
    () {
      final routeFixture = _syntheticRoute();
      final syntheticPlanner = CorrectionPlanner(
        routeRegistry: CorrectionRouteRegistry(routes: [routeFixture]),
      );
      final root = _syntheticRule(
        'synthetic_root',
        priority: 10,
        sourcePath: 'root',
      );
      final second = _syntheticRule(
        'synthetic_second',
        priority: 5,
        sourcePath: 'second',
        prerequisites: const ['synthetic_root'],
      );
      final third = _syntheticRule(
        'synthetic_third',
        priority: 1,
        sourcePath: 'third',
        prerequisites: const ['synthetic_root', 'synthetic_second'],
      );
      final otherState = _syntheticRule(
        'synthetic_other_state',
        priority: 0,
        sourcePath: 'other-state',
        jurisdiction: 'SYNTHETIC-OTHER-STATE',
      );
      final otherScheme = _syntheticRule(
        'synthetic_other_scheme',
        priority: 0,
        sourcePath: 'other-scheme',
        scheme: 'SYNTHETIC-OTHER-SCHEME',
      );
      final comparison = _syntheticComparison();
      final ruleSet = [third, otherState, second, otherScheme, root];
      final actions = syntheticPlanner.forCase(
        ruleSet,
        [comparison],
        needsVerificationKeys: {comparison.reviewKey},
      );

      expect(actions.map((action) => action.applicableRuleIds.single), [
        'synthetic_root',
        'synthetic_second',
        'synthetic_third',
      ]);
      expect(actions.first.prerequisites, isEmpty);
      expect(actions[1].prerequisites, [actions.first.id]);
      expect(actions[2].prerequisites, [actions.first.id, actions[1].id]);
      expect(actions.first.id, _expectedMismatchActionId(comparison.reviewKey));
      expect(actions.map((action) => action.id).toSet(), hasLength(3));
      expect(
        actions.map((action) => action.id),
        syntheticPlanner
            .forCase(
              ruleSet,
              [comparison],
              needsVerificationKeys: {comparison.reviewKey},
            )
            .map((action) => action.id),
      );
      expect(actions.first.sourceUrl, 'https://synthetic.invalid/root');
      expect(actions.map((action) => action.description), [
        'SYNTHETIC TEST ONLY: synthetic_root',
        'SYNTHETIC TEST ONLY: synthetic_second',
        'SYNTHETIC TEST ONLY: synthetic_third',
      ]);
      expect(actions.map((action) => action.relevantDocument), [
        'Synthetic record for synthetic_root',
        'Synthetic record for synthetic_second',
        'Synthetic record for synthetic_third',
      ]);
      expect(actions.map((action) => action.office), [
        'Illustrative demo only: Synthetic test office for synthetic_root',
        'Illustrative demo only: Synthetic test office for synthetic_second',
        'Illustrative demo only: Synthetic test office for synthetic_third',
      ]);
      expect(
        actions[0].preparation,
        contains('Synthetic test instruction for synthetic_root'),
      );
      expect(
        actions[1].preparation,
        contains('Synthetic test instruction for synthetic_second'),
      );
      expect(
        actions[2].preparation,
        contains('Synthetic test instruction for synthetic_third'),
      );
      expect(actions.map((action) => action.sourceUrl), [
        'https://synthetic.invalid/root',
        'https://synthetic.invalid/second',
        'https://synthetic.invalid/third',
      ]);
      expect(actions.map((action) => action.verificationStatus), [
        'synthetic_fixture',
        'synthetic_fixture',
        'synthetic_fixture',
      ]);
      expect(actions.map((action) => action.effectiveDate), [
        'synthetic-effective-synthetic_root',
        'synthetic-effective-synthetic_second',
        'synthetic-effective-synthetic_third',
      ]);
      expect(actions.map((action) => action.lastVerified), [
        'synthetic-verified-synthetic_root',
        'synthetic-verified-synthetic_second',
        'synthetic-verified-synthetic_third',
      ]);
      expect(
        actions.map((action) => action.jurisdiction),
        everyElement('SYNTHETIC-STATE'),
      );
      expect(
        actions.map((action) => action.scheme),
        everyElement('SYNTHETIC-SCHEME'),
      );
      expect(actions.map((action) => action.priority), [10, 5, 1]);
      expect(actions.first.routes, [routeFixture]);
      expect(actions.first.routes.single.sourceUrl, routeFixture.sourceUrl);
      expect(
        actions.first.routes.single.destinationUrl,
        routeFixture.destinationUrl,
      );
      expect(
        actions.first.routes.single.disclaimer,
        contains('not a real route'),
      );
      expect(
        syntheticPlanner.routeRegistry.forComparison(
          field: 'address',
          documents: const [],
        ),
        isEmpty,
      );
      expect(actions[1].routes, isEmpty);
      expect(actions[2].routes, isEmpty);
      expect(actions.first.sourceUrl, isNot(contains('pmkisan')));
    },
  );

  test('synthetic unsupported context keeps only manual review guidance', () {
    final routeFixture = _syntheticRoute();
    final syntheticPlanner = CorrectionPlanner(
      routeRegistry: CorrectionRouteRegistry(routes: [routeFixture]),
    );
    final comparison = _syntheticComparison(stateId: 'SYNTHETIC-OTHER-STATE');
    final action = syntheticPlanner
        .forCase(
          [_syntheticRule('synthetic_root', priority: 1, sourcePath: 'root')],
          [comparison],
          needsVerificationKeys: {comparison.reviewKey},
        )
        .single;

    expect(action.applicableRuleIds, isEmpty);
    expect(action.routes, isEmpty);
    expect(action.sourceUrl, isEmpty);
    expect(action.suggestedChannel, isNull);
    expect(action.manualFallback, contains('Pause and verify'));
    expect(action.manualFallback, isNot(contains('SYNTHETIC-SCHEME')));
  });

  test('orders actions only after their dependencies', () {
    final ordered = planner.orderActions([
      _action('third', prerequisites: ['second'], priority: 1),
      _action('second', prerequisites: ['first'], priority: 2),
      _action('first', priority: 3),
    ]);

    expect(ordered.map((action) => action.id), ['first', 'second', 'third']);
  });

  test('rejects missing dependencies and dependency cycles', () {
    expect(
      () => planner.validateDependencies([
        _action('orphan', prerequisites: ['missing']),
      ]),
      throwsFormatException,
    );
    expect(
      () => planner.validateDependencies([
        _action('one', prerequisites: ['two']),
        _action('two', prerequisites: ['one']),
      ]),
      throwsFormatException,
    );
  });
}
