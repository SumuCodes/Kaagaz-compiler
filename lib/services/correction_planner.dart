import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/beneficiary_case.dart';
import '../models/location.dart';
import 'mismatch_detector.dart';
import 'field_authority_mapping.dart';
import 'correction_routes.dart';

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
    sourceUrl: json['source_url'] as String,
    verificationStatus: json['verification_status'] as String,
    effectiveDate: json['effective_date'] as String?,
    lastVerified: json['last_verified'] as String?,
    priority: json['priority'] as int,
  );
}

class CorrectionPlanner {
  const CorrectionPlanner();

  Future<List<PlannerAction>> loadRules() async {
    final jsonText = await rootBundle.loadString(
      'assets/data/correction_rules.json',
    );
    final entries = jsonDecode(jsonText) as List<dynamic>;
    final actions = entries
        .map(
          (entry) =>
              PlannerAction.fromJson(Map<String, dynamic>.from(entry as Map)),
        )
        .toList();
    validateDependencies(actions);
    return actions;
  }

  List<PlannerAction> orderActions(List<PlannerAction> actions) {
    validateDependencies(actions);
    final byId = {for (final action in actions) action.id: action};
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
        if (byId.containsKey(action.id)) {
          ordered.add(action);
          completed.add(action.id);
        }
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
    final completed = <String>{};
    while (completed.length < ids.length) {
      final ready = actions.where(
        (action) =>
            !completed.contains(action.id) &&
            action.prerequisites.every(completed.contains),
      );
      if (ready.isEmpty) {
        throw FormatException('Correction-plan dependencies contain a cycle.');
      }
      completed.addAll(ready.map((action) => action.id));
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
    const routeRegistry = CorrectionRouteRegistry();
    final eligible = comparisons.where(
      (comparison) =>
          comparison.needsAttention &&
          authorityMapping.supportsField(comparison.field) &&
          !staleComparisonKeys.contains(comparison.reviewKey) &&
          needsVerificationKeys.contains(comparison.reviewKey),
    );
    return eligible.map((comparison) {
      final applicableRules = rulesForCase(
        rules,
        stateId: comparison.stateId,
        scheme: comparison.scheme,
      );
      final assessment = authorityMapping.assess(comparison.field, [
        comparison.leftDocument,
        comparison.rightDocument,
      ]);
      final routes = applicableRules.isEmpty
          ? const <CorrectionRoute>[]
          : routeRegistry.forComparison(
              field: comparison.field,
              documents: [comparison.leftDocument, comparison.rightDocument],
            );
      final actionKey = applicableRules.isEmpty
          ? jsonEncode([
              comparison.reviewKey,
              comparison.stateId,
              comparison.scheme,
            ])
          : comparison.reviewKey;
      return PlannerAction(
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
      );
    }).toList();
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
    final applicable = rules.where((rule) {
      final ruleStateId = rule.jurisdiction == stateId
          ? rule.jurisdiction
          : LocationCatalog.stateIdForLegacyName(rule.jurisdiction);
      return ruleStateId.isNotEmpty &&
          ruleStateId == stateId &&
          rule.scheme == scheme;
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
