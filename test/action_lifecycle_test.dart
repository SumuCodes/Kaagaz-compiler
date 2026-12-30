import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/app/app_controller.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/case_repository.dart';
import 'package:kaagaz_compiler/services/correction_planner.dart';
import 'package:kaagaz_compiler/services/correction_routes.dart';
import 'package:kaagaz_compiler/services/field_authority_mapping.dart';
import 'package:kaagaz_compiler/services/mismatch_detector.dart';
import 'package:kaagaz_compiler/services/rule_provenance.dart';
import 'package:shared_preferences/shared_preferences.dart';

PlannerAction _rule(String id, {List<String> prerequisites = const []}) =>
    PlannerAction(
      id: id,
      description: 'SYNTHETIC TEST ONLY: $id',
      descriptionHi: 'SYNTHETIC TEST ONLY: $id',
      jurisdiction: 'UP',
      scheme: 'PM-Kisan',
      relevantDocument: 'Synthetic test record',
      prerequisites: prerequisites,
      office: 'Synthetic test office',
      officeHi: 'Synthetic test office',
      preparation: 'Synthetic test instruction',
      preparationHi: 'Synthetic test instruction',
      sourceUrl: 'https://synthetic.invalid/$id',
      verificationStatus: 'synthetic_fixture',
      effectiveDate: null,
      lastVerified: null,
      priority: 1,
    );

PlannerAction _copyAction(
  PlannerAction action, {
  String? id,
  String? manualFallback,
  String? whyItMatters,
  FieldAuthorityAssessment? authorityAssessment,
  List<CorrectionRoute>? routes,
  String? suggestedChannel,
  String? reviewNote,
  List<String>? prerequisites,
  String? sourceName,
  String? ruleVersion,
  String? sourceDisclaimer,
  RuleSourceFreshness? sourceFreshness,
  String? sourceVerificationStatus,
}) => PlannerAction(
  id: id ?? action.id,
  description: action.description,
  descriptionHi: action.descriptionHi,
  jurisdiction: action.jurisdiction,
  scheme: action.scheme,
  relevantDocument: action.relevantDocument,
  prerequisites: prerequisites ?? action.prerequisites,
  office: action.office,
  officeHi: action.officeHi,
  preparation: action.preparation,
  preparationHi: action.preparationHi,
  sourceUrl: action.sourceUrl,
  verificationStatus: action.verificationStatus,
  effectiveDate: action.effectiveDate,
  lastVerified: action.lastVerified,
  priority: action.priority,
  comparisonKey: action.comparisonKey,
  comparisonField: action.comparisonField,
  leftDocument: action.leftDocument,
  rightDocument: action.rightDocument,
  leftValue: action.leftValue,
  rightValue: action.rightValue,
  authorityAssessment: authorityAssessment ?? action.authorityAssessment,
  whyItMatters: whyItMatters ?? action.whyItMatters,
  manualFallback: manualFallback ?? action.manualFallback,
  reviewNote: reviewNote ?? action.reviewNote,
  suggestedChannel: suggestedChannel ?? action.suggestedChannel,
  routes: routes ?? action.routes,
  applicableRuleIds: action.applicableRuleIds,
  sourceName: sourceName ?? action.sourceName,
  ruleVersion: ruleVersion ?? action.ruleVersion,
  sourceDisclaimer: sourceDisclaimer ?? action.sourceDisclaimer,
  sourceFreshness: sourceFreshness ?? action.sourceFreshness,
  sourceVerificationStatus:
      sourceVerificationStatus ?? action.sourceVerificationStatus,
);

CorrectionRoute _copyRoute(
  CorrectionRoute route, {
  String? instructions,
  String? destinationUrl,
  String? sourceUrl,
  String? disclaimer,
  String? offlineFallback,
  String? offlineFallbackHi,
  CorrectionRouteScope? scope,
  String? category,
  String? fixChannel,
  String? fixChannelHi,
}) => CorrectionRoute(
  id: route.id,
  field: route.field,
  category: category ?? route.category,
  fixChannel: fixChannel ?? route.fixChannel,
  fixChannelHi: fixChannelHi ?? route.fixChannelHi,
  instructions: instructions ?? route.instructions,
  instructionsHi: route.instructionsHi,
  offlineFallback: offlineFallback ?? route.offlineFallback,
  offlineFallbackHi: offlineFallbackHi ?? route.offlineFallbackHi,
  destinationUrl: destinationUrl ?? route.destinationUrl,
  sourceUrl: sourceUrl ?? route.sourceUrl,
  verifiedOn: route.verifiedOn,
  scope: scope ?? route.scope,
  disclaimer: disclaimer ?? route.disclaimer,
  disclaimerHi: route.disclaimerHi,
);

BeneficiaryCase _case({
  String stateId = 'UP',
  String state = 'Uttar Pradesh',
  String scheme = 'PM-Kisan',
  String bankName = 'Ramesh K.',
}) => BeneficiaryCase(
  id: 'lifecycle-case',
  beneficiaryName: 'Ramesh Kumar',
  district: 'Lucknow',
  state: state,
  stateId: stateId,
  scheme: scheme,
  createdAt: DateTime(2026),
  documents: {
    DocumentType.aadhaar: const DocumentRecord(
      type: DocumentType.aadhaar,
      name: 'Ramesh Kumar',
    ),
    DocumentType.bankPassbook: DocumentRecord(
      type: DocumentType.bankPassbook,
      name: bankName,
    ),
  },
);

List<PlannerAction> _planFor(List<PlannerAction> rules, BeneficiaryCase item) {
  const detector = MismatchDetector();
  final comparisons = detector.compareCase(item);
  final needsVerificationKeys = <String>{};
  for (final comparison in comparisons.where((item) => item.needsAttention)) {
    final review = item.mismatchReviews[comparison.reviewKey];
    if (review == null ||
        (!review.isStale &&
            (review.decision == MismatchDecision.unresolved ||
                review.decision == MismatchDecision.needsVerification))) {
      needsVerificationKeys.add(comparison.reviewKey);
    }
  }
  return const CorrectionPlanner().forCase(
    rules,
    comparisons,
    needsVerificationKeys: needsVerificationKeys,
    notesByComparison: {
      for (final entry in item.mismatchReviews.entries)
        if (!entry.value.isStale && entry.value.note.isNotEmpty)
          entry.key: entry.value.note,
    },
    staleComparisonKeys: {
      for (final entry in item.mismatchReviews.entries)
        if (entry.value.isStale) entry.key,
    },
  );
}

class _LifecycleFixture {
  const _LifecycleFixture({required this.controller, required this.rules});

  final AppController controller;
  final List<PlannerAction> rules;
  List<PlannerAction> get actions =>
      _planFor(rules, controller.caseById('lifecycle-case'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<_LifecycleFixture> createFixture(List<PlannerAction> rules) async {
    SharedPreferences.setMockInitialValues({});
    final controller = AppController(
      repository: CaseRepository(),
      correctionRulesLoader: () async => rules,
    );
    await controller.initialize();
    await controller.saveCase(_case());
    final comparisons = const MismatchDetector().compareCase(
      controller.caseById('lifecycle-case'),
    );
    await controller.reconcileMismatchReviews('lifecycle-case', comparisons);
    return _LifecycleFixture(controller: controller, rules: rules);
  }

  test(
    'prerequisite completion and reopening gate dependent actions',
    () async {
      final fixture = await createFixture([
        _rule('root'),
        _rule('dependent', prerequisites: ['root']),
      ]);
      addTearDown(fixture.controller.dispose);
      final plan = fixture.actions;
      final root = plan.firstWhere(
        (action) => action.applicableRuleIds.single == 'root',
      );
      final dependent = plan.firstWhere(
        (action) => action.applicableRuleIds.single == 'dependent',
      );

      await expectLater(
        fixture.controller.setActionCompleted(
          'lifecycle-case',
          dependent,
          true,
          plan,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'completePrerequisite',
          ),
        ),
      );

      await fixture.controller.setActionCompleted(
        'lifecycle-case',
        root,
        true,
        plan,
      );
      expect(
        dependent.prerequisites.every(
          fixture.controller
              .caseById('lifecycle-case')
              .completedActionIds
              .contains,
        ),
        isTrue,
      );
      await fixture.controller.setActionCompleted(
        'lifecycle-case',
        root,
        false,
        plan,
      );
      expect(
        dependent.prerequisites.every(
          fixture.controller
              .caseById('lifecycle-case')
              .completedActionIds
              .contains,
        ),
        isFalse,
      );
      await expectLater(
        fixture.controller.setActionCompleted(
          'lifecycle-case',
          dependent,
          true,
          plan,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'completePrerequisite',
          ),
        ),
      );

      await fixture.controller.setActionCompleted(
        'lifecycle-case',
        root,
        true,
        plan,
      );
      await fixture.controller.setActionCompleted(
        'lifecycle-case',
        dependent,
        true,
        plan,
      );
      await expectLater(
        fixture.controller.setActionCompleted(
          'lifecycle-case',
          root,
          false,
          plan,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'undoDependent',
          ),
        ),
      );
      expect(fixture.controller.caseById('lifecycle-case').completedActionIds, {
        root.id,
        dependent.id,
      });
    },
  );

  test(
    'all prerequisites are required and obsolete IDs invalidate a plan',
    () async {
      final fixture = await createFixture([
        _rule('first'),
        _rule('second'),
        _rule('dependent', prerequisites: ['first', 'second']),
      ]);
      addTearDown(fixture.controller.dispose);
      final plan = fixture.actions;
      final first = plan.firstWhere(
        (action) => action.applicableRuleIds.single == 'first',
      );
      final second = plan.firstWhere(
        (action) => action.applicableRuleIds.single == 'second',
      );
      final dependent = plan.firstWhere(
        (action) => action.applicableRuleIds.single == 'dependent',
      );

      await fixture.controller.setActionCompleted(
        'lifecycle-case',
        first,
        true,
        plan,
      );
      await expectLater(
        fixture.controller.setActionCompleted(
          'lifecycle-case',
          dependent,
          true,
          plan,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'completePrerequisite',
          ),
        ),
      );
      await fixture.controller.setActionCompleted(
        'lifecycle-case',
        second,
        true,
        plan,
      );
      await fixture.controller.setActionCompleted(
        'lifecycle-case',
        dependent,
        true,
        plan,
      );

      final obsoleteDependency = _rule(
        'new-action',
        prerequisites: ['obsolete-prerequisite'],
      );
      await expectLater(
        fixture.controller.setActionCompleted(
          'lifecycle-case',
          obsoleteDependency,
          true,
          [obsoleteDependency],
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'actionPlanStale',
          ),
        ),
      );
    },
  );

  test(
    'same-ID actions with changed safety and route metadata are rejected',
    () async {
      final fixture = await createFixture([_rule('single')]);
      addTearDown(fixture.controller.dispose);
      final plan = fixture.actions;
      final current = plan.single;
      final assessment = current.authorityAssessment!;
      final changedAssessment = FieldAuthorityAssessment(
        field: assessment.field,
        domain: AuthorityDomain.manual,
        supportedInApp: false,
        references: const [],
      );
      final route = current.routes.first;

      final changedDefinitions = [
        _copyAction(current, manualFallback: 'Changed safety fallback.'),
        _copyAction(current, whyItMatters: 'Changed safety explanation.'),
        _copyAction(current, suggestedChannel: 'Changed suggested channel.'),
        _copyAction(current, reviewNote: 'Changed review note.'),
        _copyAction(current, sourceName: 'Changed source name'),
        _copyAction(current, ruleVersion: 'changed-version'),
        _copyAction(current, sourceDisclaimer: 'Changed source disclaimer.'),
        _copyAction(
          current,
          sourceFreshness: RuleSourceFreshness.verificationOutdated,
        ),
        _copyAction(current, authorityAssessment: changedAssessment),
        _copyAction(
          current,
          authorityAssessment: FieldAuthorityAssessment(
            field: assessment.field,
            domain: assessment.domain,
            supportedInApp: assessment.supportedInApp,
            references: const [AuthorityReference.pfms],
          ),
        ),
        _copyAction(
          current,
          routes: [
            _copyRoute(route, disclaimer: 'Changed route disclaimer.'),
            ...current.routes.skip(1),
          ],
        ),
        _copyAction(
          current,
          routes: [
            _copyRoute(
              route,
              destinationUrl: 'https://synthetic.invalid/route',
            ),
            ...current.routes.skip(1),
          ],
        ),
        _copyAction(
          current,
          routes: [
            _copyRoute(route, sourceUrl: 'https://synthetic.invalid/source'),
            ...current.routes.skip(1),
          ],
        ),
        _copyAction(
          current,
          routes: [
            _copyRoute(
              route,
              offlineFallback: 'Changed offline route fallback.',
            ),
            ...current.routes.skip(1),
          ],
        ),
        _copyAction(
          current,
          routes: [
            _copyRoute(route, instructions: 'Changed route instructions.'),
            ...current.routes.skip(1),
          ],
        ),
      ];

      for (final staleDefinition in changedDefinitions) {
        expect(staleDefinition.id, current.id);
        await expectLater(
          fixture.controller.setActionCompleted(
            'lifecycle-case',
            staleDefinition,
            true,
            plan,
          ),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              'actionPlanStale',
            ),
          ),
        );
      }
      expect(
        fixture.controller.caseById('lifecycle-case').completedActionIds,
        isEmpty,
      );
    },
  );

  test(
    'review changes invalidate an old plan and current plan remains usable',
    () async {
      final fixture = await createFixture([_rule('single')]);
      addTearDown(fixture.controller.dispose);
      final comparison = const MismatchDetector()
          .compareCase(fixture.controller.caseById('lifecycle-case'))
          .single;
      final oldPlan = fixture.actions;
      await fixture.controller.setMismatchReview(
        'lifecycle-case',
        comparison.reviewKey,
        MismatchDecision.dismiss,
        'Dismissed after review',
      );

      expect(fixture.actions, isEmpty);
      await expectLater(
        fixture.controller.setActionCompleted(
          'lifecycle-case',
          oldPlan.single,
          true,
          oldPlan,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'actionPlanStale',
          ),
        ),
      );

      await fixture.controller.setMismatchReview(
        'lifecycle-case',
        comparison.reviewKey,
        MismatchDecision.needsVerification,
        'Reopened for verification',
      );
      final currentPlan = fixture.actions;
      expect(currentPlan, hasLength(1));
      expect(currentPlan.single.reviewNote, 'Reopened for verification');
      await fixture.controller.setActionCompleted(
        'lifecycle-case',
        currentPlan.single,
        true,
        currentPlan,
      );
      expect(fixture.controller.caseById('lifecycle-case').completedActionIds, {
        currentPlan.single.id,
      });
    },
  );

  test(
    'document edits invalidate old plans and recheck archives old progress',
    () async {
      final fixture = await createFixture([_rule('single')]);
      addTearDown(fixture.controller.dispose);
      final oldComparison = const MismatchDetector()
          .compareCase(fixture.controller.caseById('lifecycle-case'))
          .single;
      await fixture.controller.setMismatchReview(
        'lifecycle-case',
        oldComparison.reviewKey,
        MismatchDecision.needsVerification,
        'Synthetic lifecycle review note',
      );
      final notedPlan = fixture.actions;
      await fixture.controller.setActionCompleted(
        'lifecycle-case',
        notedPlan.single,
        true,
        notedPlan,
      );
      final current = fixture.controller.caseById('lifecycle-case');
      await fixture.controller.saveDocument(
        current.id,
        const DocumentRecord(
          type: DocumentType.bankPassbook,
          name: 'Ramesh Singh',
        ),
      );

      var edited = fixture.controller.caseById(current.id);
      expect(edited.analysisStale, isTrue);
      expect(edited.actionPlanStale, isTrue);
      await expectLater(
        fixture.controller.setActionCompleted(
          edited.id,
          notedPlan.single,
          false,
          notedPlan,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'actionPlanStale',
          ),
        ),
      );

      var comparisons = const MismatchDetector().compareCase(edited);
      await fixture.controller.reconcileMismatchReviews(edited.id, comparisons);
      edited = fixture.controller.caseById(edited.id);
      expect(edited.completedActionIds, isEmpty);
      expect(
        edited.historicalCompletedActionIds,
        contains(notedPlan.single.id),
      );
      expect(edited.mismatchReviews[oldComparison.reviewKey]!.isStale, isTrue);
      expect(
        edited.mismatchReviews[oldComparison.reviewKey]!.note,
        'Synthetic lifecycle review note',
      );

      final newComparison = comparisons.single;
      final newPlan = fixture.actions;
      expect(newComparison.reviewKey, isNot(oldComparison.reviewKey));
      expect(newPlan, hasLength(1));
      expect(newPlan.single.id, isNot(notedPlan.single.id));
      await expectLater(
        fixture.controller.setActionCompleted(
          edited.id,
          notedPlan.single,
          true,
          notedPlan,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'actionPlanStale',
          ),
        ),
      );
    },
  );

  test(
    'state and scheme changes archive progress and reject the old plan',
    () async {
      final fixture = await createFixture([_rule('single')]);
      addTearDown(fixture.controller.dispose);
      final oldPlan = fixture.actions;
      final current = fixture.controller.caseById('lifecycle-case');
      await fixture.controller.setActionCompleted(
        current.id,
        oldPlan.single,
        true,
        oldPlan,
      );

      await fixture.controller.saveCase(
        fixture.controller
            .caseById(current.id)
            .copyWith(
              state: 'Bihar',
              stateId: 'BR',
              scheme: 'SYNTHETIC-SCHEME',
            ),
      );
      var changed = fixture.controller.caseById(current.id);
      expect(changed.analysisStale, isTrue);
      expect(changed.actionPlanStale, isTrue);
      var comparisons = const MismatchDetector().compareCase(changed);
      await fixture.controller.reconcileMismatchReviews(
        changed.id,
        comparisons,
      );
      changed = fixture.controller.caseById(changed.id);
      expect(changed.completedActionIds, isEmpty);
      expect(changed.historicalCompletedActionIds, contains(oldPlan.single.id));

      final newPlan = fixture.actions;
      expect(newPlan, hasLength(1));
      expect(newPlan.single.applicableRuleIds, isEmpty);
      expect(newPlan.single.routes, isEmpty);
      expect(newPlan.single.manualFallback, contains('Pause and verify'));
      await expectLater(
        fixture.controller.setActionCompleted(
          changed.id,
          oldPlan.single,
          true,
          oldPlan,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'actionPlanStale',
          ),
        ),
      );
      await fixture.controller.setActionCompleted(
        changed.id,
        newPlan.single,
        true,
        newPlan,
      );
      expect(fixture.controller.caseById(changed.id).completedActionIds, {
        newPlan.single.id,
      });
    },
  );

  test('extra, missing and reordered supplied plans are rejected', () async {
    final fixture = await createFixture([
      _rule('root'),
      _rule('dependent', prerequisites: ['root']),
    ]);
    addTearDown(fixture.controller.dispose);
    final plan = fixture.actions;

    await expectLater(
      fixture.controller.setActionCompleted(
        'lifecycle-case',
        plan.first,
        true,
        [...plan, _copyAction(plan.first, id: 'extra-action')],
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'actionPlanStale',
        ),
      ),
    );
    await expectLater(
      fixture.controller.setActionCompleted(
        'lifecycle-case',
        plan.first,
        true,
        plan.skip(1).toList(),
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'actionPlanStale',
        ),
      ),
    );
    await expectLater(
      fixture.controller.setActionCompleted(
        'lifecycle-case',
        plan.first,
        true,
        plan.reversed.toList(),
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'actionPlanStale',
        ),
      ),
    );
  });

  test(
    'duplicate IDs and dependency cycles invalidate a supplied plan',
    () async {
      final fixture = await createFixture([_rule('single')]);
      addTearDown(fixture.controller.dispose);
      final plan = fixture.actions;

      await expectLater(
        fixture.controller.setActionCompleted(
          'lifecycle-case',
          plan.single,
          true,
          [
            _copyAction(plan.single, id: 'duplicate'),
            _copyAction(plan.single, id: 'duplicate'),
          ],
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'actionPlanStale',
          ),
        ),
      );

      await expectLater(
        fixture.controller.setActionCompleted(
          'lifecycle-case',
          plan.single,
          true,
          [
            _copyAction(
              plan.single,
              id: 'cycle-a',
              whyItMatters: 'Cycle fixture',
              prerequisites: ['cycle-b'],
            ),
            _copyAction(plan.single, id: 'cycle-b', prerequisites: ['cycle-a']),
          ],
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'actionPlanStale',
          ),
        ),
      );
    },
  );

  test(
    'dismiss and accept variation archive only completed ineligible actions',
    () async {
      final fixture = await createFixture([_rule('single')]);
      addTearDown(fixture.controller.dispose);
      final comparison = const MismatchDetector()
          .compareCase(fixture.controller.caseById('lifecycle-case'))
          .single;
      final plan = fixture.actions;
      await fixture.controller.setActionCompleted(
        'lifecycle-case',
        plan.single,
        true,
        plan,
      );
      await fixture.controller.saveCase(
        fixture.controller
            .caseById('lifecycle-case')
            .copyWith(
              completedActionIds: {plan.single.id, 'unrelated-completion'},
              historicalCompletedActionIds: {'previous-history'},
            ),
      );

      await fixture.controller.setMismatchReview(
        'lifecycle-case',
        comparison.reviewKey,
        MismatchDecision.dismiss,
        'Dismissed after beneficiary confirmation',
      );
      var item = fixture.controller.caseById('lifecycle-case');
      expect(item.completedActionIds, {'unrelated-completion'});
      expect(item.historicalCompletedActionIds, {
        'previous-history',
        plan.single.id,
      });
      expect(
        item.mismatchReviews[comparison.reviewKey]!.note,
        'Dismissed after beneficiary confirmation',
      );

      await fixture.controller.setMismatchReview(
        'lifecycle-case',
        comparison.reviewKey,
        MismatchDecision.needsVerification,
        'Reopened for verification',
      );
      item = fixture.controller.caseById('lifecycle-case');
      expect(item.completedActionIds, {'unrelated-completion'});
      await fixture.controller.setActionCompleted(
        'lifecycle-case',
        fixture.actions.single,
        true,
        fixture.actions,
      );
      item = fixture.controller.caseById('lifecycle-case');
      expect(item.completedActionIds, {
        'unrelated-completion',
        fixture.actions.single.id,
      });
      expect(item.historicalCompletedActionIds, {
        'previous-history',
        plan.single.id,
      });

      final reopenedPlan = fixture.actions;
      await fixture.controller.setMismatchReview(
        'lifecycle-case',
        comparison.reviewKey,
        MismatchDecision.acceptVariation,
        'Accepted as a variation',
      );
      item = fixture.controller.caseById('lifecycle-case');
      expect(item.completedActionIds, {'unrelated-completion'});
      expect(
        item.historicalCompletedActionIds,
        contains(reopenedPlan.single.id),
      );
      expect(
        item.mismatchReviews[comparison.reviewKey]!.note,
        'Accepted as a variation',
      );
    },
  );

  test('review-note changes invalidate old plans and refreshed plans remain usable', () async {
    final fixture = await createFixture([_rule('single')]);
    addTearDown(fixture.controller.dispose);
    final comparison = const MismatchDetector()
        .compareCase(fixture.controller.caseById('lifecycle-case'))
        .single;
    final oldPlan = fixture.actions;
    await fixture.controller.setActionCompleted(
      'lifecycle-case',
      oldPlan.single,
      true,
      oldPlan,
    );

    await fixture.controller.setMismatchReview(
      'lifecycle-case',
      comparison.reviewKey,
      MismatchDecision.needsVerification,
      'Updated beneficiary review note',
    );
    final refreshedPlan = fixture.actions;
    expect(refreshedPlan.single.reviewNote, 'Updated beneficiary review note');
    await expectLater(
      fixture.controller.setActionCompleted(
        'lifecycle-case',
        oldPlan.single,
        true,
        oldPlan,
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'actionPlanStale',
        ),
      ),
    );
    await fixture.controller.setActionCompleted(
      'lifecycle-case',
      refreshedPlan.single,
      false,
      refreshedPlan,
    );
    expect(
      fixture.controller.caseById('lifecycle-case').completedActionIds,
      isEmpty,
    );
  });

  test('unchanged reconciliation preserves completions and regenerates usable plan', () async {
    final fixture = await createFixture([_rule('single')]);
    addTearDown(fixture.controller.dispose);
    final plan = fixture.actions;
    await fixture.controller.setActionCompleted(
      'lifecycle-case',
      plan.single,
      true,
      plan,
    );
    final comparisons = const MismatchDetector().compareCase(
      fixture.controller.caseById('lifecycle-case'),
    );
    await fixture.controller.reconcileMismatchReviews(
      'lifecycle-case',
      comparisons,
    );

    final preserved = fixture.controller.caseById('lifecycle-case');
    expect(preserved.completedActionIds, {plan.single.id});
    expect(preserved.actionPlanStale, isFalse);
    expect(preserved.analysisStale, isFalse);
    final refreshed = fixture.actions;
    expect(refreshed.single.id, plan.single.id);
    await fixture.controller.setActionCompleted(
      'lifecycle-case',
      refreshed.single,
      false,
      refreshed,
    );
    expect(
      fixture.controller.caseById('lifecycle-case').completedActionIds,
      isEmpty,
    );
  });
}
