import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/app/strings.dart';
import 'package:kaagaz_compiler/l10n/generated/app_localizations.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/correction_planner.dart';
import 'package:kaagaz_compiler/services/mismatch_detector.dart';
import 'package:kaagaz_compiler/services/mismatch_review_service.dart';
import 'package:material_ui/material_ui.dart';

FieldComparison _comparison(
  String rightValue, {
  String? stateId = 'UP',
  String? scheme = 'PM-Kisan',
}) => const MismatchDetector().compareValues(
  field: 'name',
  leftDocument: DocumentType.aadhaar,
  rightDocument: DocumentType.bankPassbook,
  leftValue: 'Ramesh Kumar',
  rightValue: rightValue,
  stateId: stateId,
  scheme: scheme,
);

PlannerAction _rule() => const PlannerAction(
  id: 'verify',
  description: 'Verify records',
  descriptionHi: 'रिकॉर्ड जांचें',
  jurisdiction: 'Uttar Pradesh',
  scheme: 'PM-Kisan',
  relevantDocument: 'Names',
  prerequisites: [],
  office: 'Issuing authority',
  officeHi: 'जारीकर्ता कार्यालय',
  preparation: 'Check originals',
  preparationHi: 'मूल दस्तावेज़ जांचें',
  sourceUrl: 'https://pmkisan.gov.in/',
  verificationStatus: 'illustrative_demo',
  effectiveDate: null,
  lastVerified: null,
  priority: 1,
);

void main() {
  const reviewService = MismatchReviewService();
  const planner = CorrectionPlanner();

  test('unchanged comparisons retain decisions and notes when rechecked', () {
    final comparison = _comparison('Ramesh K.');
    final existing = {
      comparison.reviewKey: const MismatchReview(
        decision: MismatchDecision.acceptVariation,
        note: 'Confirmed with the beneficiary',
      ),
    };

    final reconciled = reviewService.reconcile(existing, [comparison]);

    expect(
      reconciled[comparison.reviewKey]?.decision,
      MismatchDecision.acceptVariation,
    );
    expect(
      reconciled[comparison.reviewKey]?.note,
      'Confirmed with the beneficiary',
    );
  });

  test('changed comparison receives a fresh unresolved review', () {
    final original = _comparison('Ramesh K.');
    final changed = _comparison('Ramesh Singh');
    final existing = {
      original.reviewKey: const MismatchReview(
        decision: MismatchDecision.dismiss,
        note: 'Earlier spelling variation',
      ),
    };

    final reconciled = reviewService.reconcile(existing, [changed]);

    expect(reconciled, hasLength(2));
    expect(reconciled[original.reviewKey]?.isStale, isTrue);
    expect(reconciled[original.reviewKey]?.decision, MismatchDecision.dismiss);
    expect(
      reconciled[changed.reviewKey]?.decision,
      MismatchDecision.unresolved,
    );
    expect(reconciled[changed.reviewKey]?.note, isEmpty);
  });

  test('unresolved and Needs verification results feed correction actions', () {
    final comparison = _comparison('Ramesh K.');
    final unresolved = reviewService.needsVerificationKeys({
      comparison.reviewKey: const MismatchReview(),
    });
    final accepted = reviewService.needsVerificationKeys({
      comparison.reviewKey: const MismatchReview(
        decision: MismatchDecision.acceptVariation,
      ),
    });
    final dismissed = reviewService.needsVerificationKeys({
      comparison.reviewKey: const MismatchReview(
        decision: MismatchDecision.dismiss,
      ),
    });
    final verification = reviewService.needsVerificationKeys({
      comparison.reviewKey: const MismatchReview(
        decision: MismatchDecision.needsVerification,
      ),
    });

    expect(
      planner.forCase(
        [_rule()],
        [comparison],
        needsVerificationKeys: unresolved,
      ),
      hasLength(1),
    );
    expect(
      planner.forCase([_rule()], [comparison], needsVerificationKeys: accepted),
      isEmpty,
    );
    expect(
      planner.forCase(
        [_rule()],
        [comparison],
        needsVerificationKeys: dismissed,
      ),
      isEmpty,
    );
    expect(
      planner.forCase(
        [_rule()],
        [comparison],
        needsVerificationKeys: verification,
      ),
      hasLength(1),
    );
  });

  test('stale mismatch decisions do not feed correction actions', () {
    final comparison = _comparison('Ramesh K.');
    final stale = reviewService.needsVerificationKeys({
      comparison.reviewKey: const MismatchReview(
        decision: MismatchDecision.needsVerification,
        isStale: true,
      ),
    });
    expect(stale, isEmpty);
    expect(
      planner.forCase([_rule()], [comparison], needsVerificationKeys: stale),
      isEmpty,
    );
  });

  test(
    'unchanged mismatch refresh preserves its action identity and review note',
    () {
      final comparison = _comparison('Ramesh K.');
      final actions = planner.forCase(
        [_rule()],
        [comparison],
        needsVerificationKeys: {comparison.reviewKey},
        notesByComparison: {comparison.reviewKey: 'Reviewed with beneficiary'},
      );
      final refreshed = planner.forCase(
        [_rule()],
        [comparison],
        needsVerificationKeys: {comparison.reviewKey},
        notesByComparison: {comparison.reviewKey: 'Reviewed with beneficiary'},
      );

      expect(actions, hasLength(1));
      expect(refreshed.single.id, actions.single.id);
      final completedActionIds = {actions.single.id};
      expect(completedActionIds.contains(refreshed.single.id), isTrue);
      expect(refreshed.single.reviewNote, 'Reviewed with beneficiary');
      expect(refreshed.single.applicableRuleIds, ['verify']);
      expect(refreshed.single.comparisonField, 'name');
      expect(refreshed.single.leftDocument, DocumentType.aadhaar);
      expect(refreshed.single.rightDocument, DocumentType.bankPassbook);
      expect(refreshed.single.sourceUrl, 'https://pmkisan.gov.in/');
      expect(refreshed.single.verificationStatus, 'illustrative_demo');
      expect(
        refreshed.single.suggestedChannel,
        'Aadhaar Enrolment/Update Centre; '
        'Bank record verification; PM-Kisan status reference; '
        'PM-Kisan portal / Farmers Corner',
      );
      expect(refreshed.single.routes.map((route) => route.id), [
        'aadhaar_demographic_centre',
        'bank_record_manual_verification',
        'pm_kisan_portal_reference',
      ]);
      expect(refreshed.single.manualFallback, contains('pause and verify'));
    },
  );

  test('unsupported state keeps mismatch review with manual fallback only', () {
    final comparison = _comparison('Ramesh K.', stateId: 'BR');
    final action = planner
        .forCase(
          [_rule()],
          [comparison],
          needsVerificationKeys: {comparison.reviewKey},
        )
        .single;

    expect(action.comparisonKey, comparison.reviewKey);
    expect(action.applicableRuleIds, isEmpty);
    expect(action.routes, isEmpty);
    expect(action.suggestedChannel, isNull);
    expect(action.office, contains('guidance unavailable'));
    expect(action.manualFallback?.toLowerCase(), contains('pause and verify'));
  });

  test('action identity changes when its unsupported case context changes', () {
    final supportedComparison = _comparison('Ramesh K.');
    final unsupportedComparison = _comparison('Ramesh K.', stateId: 'BR');
    final supported = planner
        .forCase(
          [_rule()],
          [supportedComparison],
          needsVerificationKeys: {supportedComparison.reviewKey},
        )
        .single;
    final unsupported = planner
        .forCase(
          [_rule()],
          [unsupportedComparison],
          needsVerificationKeys: {unsupportedComparison.reviewKey},
        )
        .single;

    expect(supported.id, isNot(unsupported.id));
    expect(supportedComparison.reviewKey, unsupportedComparison.reviewKey);
  });

  test('planner rejects explicitly stale comparison keys', () {
    final comparison = _comparison('Ramesh K.');
    expect(
      planner.forCase(
        [_rule()],
        [comparison],
        needsVerificationKeys: {comparison.reviewKey},
        staleComparisonKeys: {comparison.reviewKey},
      ),
      isEmpty,
    );
  });

  test('unsupported fields do not create correction actions', () {
    final comparison = const MismatchDetector().compareValues(
      field: 'accountNumber',
      leftDocument: DocumentType.bankPassbook,
      rightDocument: DocumentType.aadhaar,
      leftValue: '10000001',
      rightValue: '10000002',
    );
    final actions = planner.forCase(
      [_rule()],
      [comparison],
      needsVerificationKeys: {comparison.reviewKey},
    );
    expect(actions, isEmpty);
  });

  test('review decisions are localized in English and Hindi', () {
    final english = lookupAppLocalizations(const Locale('en'));
    final hindi = lookupAppLocalizations(const Locale('hi'));

    expect(english.acceptVariation, 'Accept as variation');
    expect(english.needsVerification, 'Needs verification');
    expect(localizedSafetyText('en', 'manualReviewAction'), contains('Review'));
    expect(
      localizedSafetyText('hi', 'manualReviewAction').codeUnitAt(0),
      0x0915,
    );
    expect(hindi.acceptVariation, 'भिन्नता स्वीकार करें');
    expect(hindi.needsVerification, 'पुष्टि आवश्यक');
  });
}
