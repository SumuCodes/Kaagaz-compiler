import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/beneficiary_case.dart';
import '../models/location.dart';
import 'mismatch_detector.dart';
import 'field_authority_mapping.dart';
import 'correction_routes.dart';
import 'rule_validation.dart';
import 'rule_provenance.dart';

class PlannerAction {
  const PlannerAction({
    required this.id,
    required this.description,
    required this.descriptionHi,
    required this.jurisdiction,
    required this.scheme,
    required this.relevantDocument,
    required this.prerequisites,
    required this.office,
    required this.officeHi,
    required this.preparation,
    required this.preparationHi,
    required this.sourceUrl,
    required this.verificationStatus,
    required this.effectiveDate,
    required this.lastVerified,
    required this.priority,
    this.comparisonKey,
    this.comparisonField,
    this.leftDocument,
    this.rightDocument,
    this.leftValue,
    this.rightValue,
    this.authorityAssessment,
    this.whyItMatters,
    this.manualFallback,
    this.reviewNote,
    this.suggestedChannel,
    this.routes = const [],
    this.applicableRuleIds = const [],
    this.sourceName,
    this.ruleVersion,
    this.sourceDisclaimer,
    this.sourceFreshness = RuleSourceFreshness.unverified,
    this.sourceVerificationStatus,
  });

  final String id;
  final String description;
  final String descriptionHi;
  final String jurisdiction;
  final String scheme;
  final String relevantDocument;
  final List<String> prerequisites;
  final String office;
  final String officeHi;
  final String preparation;
  final String preparationHi;
  final String sourceUrl;
  final String verificationStatus;
  final String? effectiveDate;
  final String? lastVerified;
  final int priority;
  final String? comparisonKey;
  final String? comparisonField;
  final DocumentType? leftDocument;
  final DocumentType? rightDocument;
  final String? leftValue;
  final String? rightValue;
  final FieldAuthorityAssessment? authorityAssessment;
  final String? whyItMatters;
  final String? manualFallback;
  final String? reviewNote;
  final String? suggestedChannel;
  final List<CorrectionRoute> routes;
  final List<String> applicableRuleIds;
  final String? sourceName;
  final String? ruleVersion;
  final String? sourceDisclaimer;
  final RuleSourceFreshness sourceFreshness;
  final String? sourceVerificationStatus;

  bool get isIllustrative => verificationStatus != 'verified';

  factory PlannerAction.fromJson(Map<String, dynamic> json) => PlannerAction(
    id: json['id'] as String,
    description: json['description'] as String,
    descriptionHi: json['description_hi'] as String,
    jurisdiction: json['jurisdiction'] as String,
    scheme: json['scheme'] as String,
    relevantDocument: json['relevant_document'] as String,
    prerequisites: List<String>.from(json['prerequisites'] as List),
    office: json['office'] as String,
    officeHi: json['office_hi'] as String,
    preparation: json['preparation'] as String,
    preparationHi: json['preparation_hi'] as String,
    sourceUrl: json['source_url'] as String? ?? '',
    verificationStatus: json['verification_status'] as String,
    effectiveDate: json['effective_date'] as String?,
    lastVerified: json['last_verified'] as String?,
    priority: json['priority'] as int,
    sourceName: json['source_name'] as String?,
    ruleVersion: json['rule_version'] as String?,
    sourceDisclaimer: json['source_disclaimer'] as String?,
  );
}

class CorrectionPlanner {
  const CorrectionPlanner({
    this.routeRegistry = const CorrectionRouteRegistry(),
  });

  final CorrectionRouteRegistry routeRegistry;

  Future<List<PlannerAction>> loadRules() async {
    final result = await loadRulesWithDiagnostics();
    final fatal = result.diagnostics.where(
      (diagnostic) =>
          diagnostic.status == RuleDiagnosticStatus.rejected &&
          (diagnostic.category == RuleDiagnosticCategory.malformedJson ||
              diagnostic.category == RuleDiagnosticCategory.assetLoadFailure),
    );
    if (fatal.isNotEmpty) {
      throw RuleLoadException(fatal.first.explanation);
    }
    return result.rules;
  }

  Future<RuleLoadResult> loadRulesWithDiagnostics({String? jsonText}) async {
    String text;
    try {
      text =
          jsonText ??
          await rootBundle.loadString('assets/data/correction_rules.json');
    } on Object catch (error) {
      return RuleLoadResult(
        rules: const [],
        diagnostics: [
          RuleDiagnostic(
            index: -1,
            category: RuleDiagnosticCategory.assetLoadFailure,
            explanation: 'Correction rules asset could not be loaded: $error',
            status: RuleDiagnosticStatus.rejected,
          ),
        ],
      );
    }

    try {
      final decoded = jsonDecode(text);
      if (decoded is! List) {
        return RuleLoadResult(
          rules: const [],
          diagnostics: const [
            RuleDiagnostic(
              index: -1,
              category: RuleDiagnosticCategory.malformedJson,
              explanation: 'Correction rules JSON must contain an array.',
              status: RuleDiagnosticStatus.rejected,
            ),
          ],
        );
      }
      return const RuleValidationService().validateEntries(decoded);
    } on FormatException catch (error) {
      return RuleLoadResult(
        rules: const [],
        diagnostics: [
          RuleDiagnostic(
            index: -1,
            category: RuleDiagnosticCategory.malformedJson,
            explanation: 'Correction rules JSON is malformed: $error',
            status: RuleDiagnosticStatus.rejected,
          ),
        ],
      );
    } on Object catch (error) {
      return RuleLoadResult(
        rules: const [],
        diagnostics: [
          RuleDiagnostic(
            index: -1,
            category: RuleDiagnosticCategory.malformedJson,
            explanation: 'Correction rules could not be decoded safely: $error',
            status: RuleDiagnosticStatus.rejected,
          ),
        ],
      );
    }
  }

  List<PlannerAction> orderActions(List<PlannerAction> actions) {
    validateDependencies(actions);
    final completed = <String>{};
    final ordered = <PlannerAction>[];
    while (ordered.length < actions.length) {
      final ready =
          actions
              .where(
                (action) =>
                    !completed.contains(action.id) &&
                    action.prerequisites.every(completed.contains),
              )
              .toList()
            ..sort((a, b) => a.priority.compareTo(b.priority));
      if (ready.isEmpty) {
        throw FormatException('Correction-plan dependencies contain a cycle.');
      }
      for (final action in ready) {
        ordered.add(action);
        completed.add(action.id);
      }
    }
    return ordered;
  }

  void validateDependencies(List<PlannerAction> actions) {
    final ids = actions.map((action) => action.id).toSet();
    if (ids.length != actions.length) {
      throw FormatException('Correction-plan action IDs must be unique.');
    }
    for (final action in actions) {
      final unknown = action.prerequisites.where((id) => !ids.contains(id));
      if (unknown.isNotEmpty) {
        throw FormatException(
          'Action ${action.id} has unknown prerequisites: ${unknown.join(', ')}.',
        );
      }
    }
    orderActionsWithoutValidation(actions, ids);
  }

  void orderActionsWithoutValidation(
    List<PlannerAction> actions,
    Set<String> ids,
  ) {
    final byId = {for (final action in actions) action.id: action};
    final state = <String, int>{};
    void visit(String id) {
      final current = state[id] ?? 0;
      if (current == 1) {
        throw FormatException('Correction-plan dependencies contain a cycle.');
      }
      if (current == 2) return;
      state[id] = 1;
      for (final prerequisite in byId[id]!.prerequisites) {
        visit(prerequisite);
      }
      state[id] = 2;
    }

    for (final id in ids) {
      visit(id);
    }
  }

  List<PlannerAction> forCase(
    List<PlannerAction> rules,
    List<FieldComparison> comparisons, {
    required Set<String> needsVerificationKeys,
    Map<String, String> notesByComparison = const {},
    Set<String> staleComparisonKeys = const {},
  }) {
    const authorityMapping = FieldAuthorityMapping();
    final eligible = comparisons.where(
      (comparison) =>
          comparison.needsAttention &&
          authorityMapping.supportsField(comparison.field) &&
          !staleComparisonKeys.contains(comparison.reviewKey) &&
          needsVerificationKeys.contains(comparison.reviewKey),
    );
    final actions = eligible.expand((comparison) {
      final applicableRules = rulesForCase(
        rules,
        stateId: comparison.stateId,
        scheme: comparison.scheme,
      );
      final assessment = authorityMapping.assess(comparison.field, [
        comparison.leftDocument,
        comparison.rightDocument,
      ]);
      if (applicableRules.isNotEmpty) {
        return _actionsForRules(
          comparison,
          applicableRules,
          assessment: assessment,
          notesByComparison: notesByComparison,
          routes: routeRegistry.forComparison(
            field: comparison.field,
            documents: [comparison.leftDocument, comparison.rightDocument],
            stateId: comparison.stateId,
            scheme: comparison.scheme ?? '',
          ),
        );
      }
      final routes = applicableRules.isEmpty
          ? const <CorrectionRoute>[]
          : routeRegistry.forComparison(
              field: comparison.field,
              documents: [comparison.leftDocument, comparison.rightDocument],
              stateId: comparison.stateId,
              scheme: comparison.scheme ?? '',
            );
      final actionKey = applicableRules.isEmpty
          ? jsonEncode([
              comparison.reviewKey,
              comparison.stateId,
              comparison.scheme,
            ])
          : comparison.reviewKey;
      return [
        PlannerAction(
          id: 'mismatch_${_stableId(actionKey)}',
          description: 'Review this difference with the beneficiary before changing a record.',
          descriptionHi: 'रिकॉर्ड में बदलाव से पहले लाभार्थी के साथ इस अंतर की समीक्षा करें।',
          jurisdiction: comparison.stateId ?? '',
          scheme: comparison.scheme ?? '',
          relevantDocument:
              '${comparison.leftDocument.name}, ${comparison.rightDocument.name}',
          prerequisites: const [],
          office: routes.isNotEmpty
              ? routes.map((route) => route.fixChannel).join('; ')
              : applicableRules.isEmpty
              ? 'State- and scheme-specific guidance unavailable; manual verification required'
              : 'Manual verification required',
          officeHi: routes.isNotEmpty
              ? routes.map((route) => route.fixChannelHi).join('; ')
              : applicableRules.isEmpty
              ? '\u0907\u0938 \u0930\u093E\u091C\u094D\u092F \u0914\u0930 \u092F\u094B\u091C\u0928\u093E \u0915\u0947 \u0932\u093F\u090F \u0935\u093F\u0936\u093F\u0937\u094D\u091F \u0938\u0941\u0927\u093E\u0930 \u092E\u093E\u0930\u094D\u0917\u0926\u0930\u094D\u0936\u0928 \u0909\u092A\u0932\u092C\u094D\u0927 \u0928\u0939\u0940\u0902 \u0939\u0948; \u092E\u0948\u0928\u094d\u092f\u0941\u0905\u0932 \u092A\u0941\u0937\u094d\u091f\u093F \u0906\u0935\u0936\u094d\u092f\u0915 \u0939\u0948'
              : '\u092e\u0948\u0928\u094d\u092f\u0941\u0905\u0932 \u092a\u0941\u0937\u094d\u091f\u093f \u0906\u0935\u0936\u094d\u092f\u0915',
          preparation: 'Review both original records and confirm which value, if any, needs correction.',
          preparationHi: 'दोनों मूल रिकॉर्ड देखें और पुष्टि करें कि किस मान में, यदि कोई हो, सुधार चाहिए।',
          sourceUrl: '',
          verificationStatus: 'manual_review',
          effectiveDate: null,
          lastVerified: null,
          priority: 1,
          sourceFreshness: RuleSourceFreshness.illustrative,
          comparisonKey: comparison.reviewKey,
          comparisonField: comparison.field,
          leftDocument: comparison.leftDocument,
          rightDocument: comparison.rightDocument,
          leftValue: comparison.leftValue,
          rightValue: comparison.rightValue,
          authorityAssessment: assessment,
          whyItMatters: 'Different values are recorded for the same field. Verify whether this affects the case before requesting any change.',
          manualFallback: applicableRules.isEmpty
              ? 'No state- and scheme-specific correction guidance is available for this case. Pause and verify directly with the record issuers. Missing guidance does not indicate rejection or ineligibility.'
              : 'If the relevant source or correction route is unclear, pause and verify with the record issuers. This plan does not confirm a government procedure.',
          reviewNote: notesByComparison[comparison.reviewKey],
          suggestedChannel: routes.isEmpty
              ? null
              : routes.map((route) => route.fixChannel).join('; '),
          routes: routes,
          applicableRuleIds: applicableRules.map((rule) => rule.id).toList(),
        ),
      ];
    }).toList();
    return orderActions(actions);
  }

  List<PlannerAction> _actionsForRules(
    FieldComparison comparison,
    List<PlannerAction> rules, {
    required FieldAuthorityAssessment assessment,
    required Map<String, String> notesByComparison,
    required List<CorrectionRoute> routes,
  }) {
    final actionIds = <String, String>{};
    for (var index = 0; index < rules.length; index++) {
      final rule = rules[index];
      actionIds[rule.id] = index == 0
          ? 'mismatch_${_stableId(comparison.reviewKey)}'
          : 'mismatch_${_stableId(jsonEncode([comparison.reviewKey, rule.id]))}';
    }

    return [
      for (var index = 0; index < rules.length; index++)
        _actionFromRule(
          rules[index],
          actionIds[rules[index].id]!,
          comparison,
          prerequisites: rules[index].prerequisites
              .map((id) => actionIds[id]!)
              .toList(growable: false),
          assessment: index == 0 ? assessment : null,
          reviewNote: index == 0
              ? notesByComparison[comparison.reviewKey]
              : null,
          comparisonDetails: index == 0,
          routes: index == 0 ? routes : const [],
        ),
    ];
  }

  PlannerAction _actionFromRule(
    PlannerAction rule,
    String actionId,
    FieldComparison comparison, {
    required List<String> prerequisites,
    required FieldAuthorityAssessment? assessment,
    required String? reviewNote,
    required bool comparisonDetails,
    required List<CorrectionRoute> routes,
  }) {
    final illustrative = rule.isIllustrative;
    final officePrefix = illustrative ? 'Illustrative demo only: ' : '';
    final officePrefixHi = illustrative
        ? '\u0909\u0926\u093E\u0939\u0930\u0923 \u0921\u0947\u092E\u094B \u092E\u093E\u0930\u094D\u0917\u0926\u0930\u094D\u0936\u0928 \u092E\u093E\u0924\u094D\u0930: '
        : '';
    final relevantDocuments = rule.relevantDocument.trim().isEmpty
        ? ''
        : 'Relevant records to review: ${rule.relevantDocument}. ';
    final relevantDocumentsHi = rule.relevantDocument.trim().isEmpty
        ? ''
        : 'समीक्षा के लिए संबंधित रिकॉर्ड: ${rule.relevantDocument}. ';
    final illustrativeCaution = illustrative
        ? 'Illustrative demo guidance only; confirm current steps with the relevant record issuers. '
        : '';
    final illustrativeCautionHi = illustrative
        ? '\u092F\u0939 \u0921\u0947\u092E\u094B \u092E\u093E\u0930\u094D\u0917\u0926\u0930\u094D\u0936\u0928 \u0939\u0948; \u092E\u094C\u091C\u0942\u0926\u093E \u0915\u0926\u092E\u094B\u0902 \u0915\u0940 \u092A\u0941\u0937\u094D\u091F\u093F \u0930\u093F\u0915\u0949\u0930\u094D\u0921 \u091C\u093E\u0930\u0940 \u0915\u0930\u0928\u0947 \u0935\u093E\u0932\u0947 \u0938\u0947 \u0915\u0930\u0947\u0902. '
        : '';
    final sourceReference = illustrative && rule.sourceUrl.trim().isNotEmpty
        ? 'Rule source reference (not a verified correction destination): ${rule.sourceUrl}. '
        : '';
    final sourceReferenceHi = illustrative && rule.sourceUrl.trim().isNotEmpty
        ? 'नियम स्रोत संदर्भ (सत्यापित सुधार गंतव्य नहीं): ${rule.sourceUrl}. '
        : '';
    final preparation =
        '$illustrativeCaution$relevantDocuments${rule.preparation} '
        '$sourceReference';
    final preparationHi =
        '$illustrativeCautionHi$relevantDocumentsHi${rule.preparationHi} '
        '$sourceReferenceHi';
    return PlannerAction(
      id: actionId,
      description: rule.description,
      descriptionHi: rule.descriptionHi,
      jurisdiction: rule.jurisdiction,
      scheme: rule.scheme,
      relevantDocument: rule.relevantDocument,
      prerequisites: prerequisites,
      office: '$officePrefix${rule.office}',
      officeHi: '$officePrefixHi${rule.officeHi}',
      preparation: preparation.trim(),
      preparationHi: preparationHi.trim(),
      sourceUrl: rule.sourceUrl,
      verificationStatus: rule.verificationStatus,
      effectiveDate: rule.effectiveDate,
      lastVerified: rule.lastVerified,
      priority: rule.priority,
      sourceName: rule.sourceName,
      ruleVersion: rule.ruleVersion,
      sourceDisclaimer: rule.sourceDisclaimer,
      sourceFreshness: rule.sourceFreshness,
      sourceVerificationStatus:
          rule.sourceVerificationStatus ?? rule.verificationStatus,
      comparisonField: comparisonDetails ? comparison.field : null,
      leftDocument: comparisonDetails ? comparison.leftDocument : null,
      rightDocument: comparisonDetails ? comparison.rightDocument : null,
      leftValue: comparisonDetails ? comparison.leftValue : null,
      rightValue: comparisonDetails ? comparison.rightValue : null,
      authorityAssessment: assessment,
      whyItMatters: rule.description,
      manualFallback: routes.isEmpty
          ? 'This rule is illustrative and does not confirm a government procedure. Verify with the relevant record issuers.'
          : 'If the relevant source or correction route is unclear, pause and verify with the record issuers. This plan does not confirm a government procedure.',
      reviewNote: reviewNote,
      suggestedChannel: routes.isEmpty
          ? null
          : routes.map((route) => route.fixChannel).join('; '),
      routes: routes,
      applicableRuleIds: [rule.id],
    );
  }

  List<PlannerAction> rulesForCase(
    List<PlannerAction> rules, {
    required String? stateId,
    required String? scheme,
  }) {
    if (stateId == null ||
        stateId.trim().isEmpty ||
        scheme == null ||
        scheme.trim().isEmpty) {
      return const [];
    }
    final canonicalStateId = LocationCatalog.canonicalStateId(stateId);
    final exactCaseStateId = stateId.trim();
    final applicable = rules.where((rule) {
      final ruleStateId = LocationCatalog.canonicalStateId(rule.jurisdiction);
      final contextMatches = canonicalStateId.isNotEmpty
          ? ruleStateId.isNotEmpty && ruleStateId == canonicalStateId
          : rule.jurisdiction.trim().toUpperCase() ==
                  exactCaseStateId.toUpperCase();
      return contextMatches && rule.scheme.trim() == scheme.trim();
    });
    final applicableById = {for (final rule in applicable) rule.id: rule};
    final selectedIds = applicableById.keys.toSet();
    var removedDependency = true;
    while (removedDependency) {
      removedDependency = false;
      for (final id in selectedIds.toList()) {
        final rule = applicableById[id]!;
        if (rule.prerequisites.any(
          (dependency) => !selectedIds.contains(dependency),
        )) {
          selectedIds.remove(id);
          removedDependency = true;
        }
      }
    }
    return orderActions(
      applicableById.values
          .where((rule) => selectedIds.contains(rule.id))
          .toList(),
    );
  }

  String _stableId(String key) {
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode(key)) {
      hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
