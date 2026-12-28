import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/correction_planner.dart';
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
