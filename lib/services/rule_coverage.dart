import '../models/beneficiary_case.dart';
import '../models/location.dart';
import 'correction_planner.dart';
import 'correction_routes.dart';
import 'field_authority_mapping.dart';
import 'rule_provenance.dart';
import 'rule_validation.dart';

enum RuleCoverageStatus {
  supported,
  partiallySupported,
  unsupported,
  unverified,
  noApplicableRules,
}

class RuleCoverageItem {
  const RuleCoverageItem({
    required this.key,
    required this.status,
    required this.description,
  });

  final String key;
  final RuleCoverageStatus status;
  final String description;

  Map<String, Object?> toJson() => {
    'key': key,
    'status': status.name,
    'description': description,
  };
}

class RuleCoverageReport {
  const RuleCoverageReport({
    required this.states,
    required this.schemes,
    required this.fields,
    required this.documentCombinations,
    required this.missingSourceMetadata,
    required this.outdatedSources,
    required this.excludedRules,
    required this.stateSchemeCombinations,
    required this.unsupportedStateSchemeCombinations,
  });

  final List<RuleCoverageItem> states;
  final List<RuleCoverageItem> schemes;
  final List<RuleCoverageItem> fields;
  final List<RuleCoverageItem> documentCombinations;
  final List<RuleCoverageItem> missingSourceMetadata;
  final List<RuleCoverageItem> outdatedSources;
  final List<RuleCoverageItem> excludedRules;
  final List<RuleCoverageItem> stateSchemeCombinations;
  final List<RuleCoverageItem> unsupportedStateSchemeCombinations;

  Map<String, Object?> toJson() => {
    'states': states.map((item) => item.toJson()).toList(),
    'schemes': schemes.map((item) => item.toJson()).toList(),
    'fields': fields.map((item) => item.toJson()).toList(),
    'documentCombinations': documentCombinations
        .map((item) => item.toJson())
        .toList(),
    'missingSourceMetadata': missingSourceMetadata
        .map((item) => item.toJson())
        .toList(),
    'outdatedSources': outdatedSources.map((item) => item.toJson()).toList(),
    'excludedRules': excludedRules.map((item) => item.toJson()).toList(),
    'stateSchemeCombinations': stateSchemeCombinations
        .map((item) => item.toJson())
        .toList(),
    'unsupportedStateSchemeCombinations': unsupportedStateSchemeCombinations
        .map((item) => item.toJson())
        .toList(),
  };
}

class RuleCoverageService {
  const RuleCoverageService({
    this.routeRegistry = const CorrectionRouteRegistry(),
  });

  final CorrectionRouteRegistry routeRegistry;

  RuleCoverageReport audit(
    List<PlannerAction> acceptedRules,
    List<RuleDiagnostic> diagnostics,
  ) {
    final rulesByState = <String, List<PlannerAction>>{};
    final schemes = <String>{};
    for (final rule in acceptedRules) {
      schemes.add(rule.scheme);
      final resolvedId = LocationCatalog.canonicalStateId(rule.jurisdiction);
      if (LocationCatalog.isKnownStateId(resolvedId)) {
        rulesByState.putIfAbsent(resolvedId, () => []).add(rule);
      }
    }

    final states = LocationCatalog.knownStateIds.map((stateId) {
      final stateRules = rulesByState[stateId] ?? const <PlannerAction>[];
      final status = stateRules.isEmpty
          ? RuleCoverageStatus.unsupported
          : stateRules.every((rule) => rule.isIllustrative)
          ? RuleCoverageStatus.unverified
          : stateRules.any((rule) => rule.isIllustrative)
          ? RuleCoverageStatus.partiallySupported
          : RuleCoverageStatus.supported;
      return RuleCoverageItem(
        key: stateId,
        status: status,
        description: switch (status) {
          RuleCoverageStatus.supported =>
            'Verified rules are available for this state.',
          RuleCoverageStatus.partiallySupported =>
            'Some rules are verified; others are illustrative.',
          RuleCoverageStatus.unverified => 'Rules exist, but all available guidance is illustrative or unverified.',
          RuleCoverageStatus.unsupported =>
            'No validated state-specific rule is available.',
          RuleCoverageStatus.noApplicableRules =>
            'No rule is applicable to this state.',
        },
      );
    }).toList()..sort((a, b) => a.key.compareTo(b.key));

    final schemeItems = schemes.map((scheme) {
      final matching = acceptedRules
          .where((rule) => rule.scheme == scheme)
          .toList(growable: false);
      final fullyVerified =
          matching.isNotEmpty &&
          matching.every(
            (rule) =>
                !rule.isIllustrative &&
                rule.sourceFreshness == RuleSourceFreshness.verified,
          );
      final anyVerified = matching.any(
        (rule) =>
            !rule.isIllustrative &&
            rule.sourceFreshness == RuleSourceFreshness.verified,
      );
      return RuleCoverageItem(
        key: scheme,
        status: fullyVerified
            ? RuleCoverageStatus.supported
            : anyVerified
            ? RuleCoverageStatus.partiallySupported
            : RuleCoverageStatus.unverified,
        description: fullyVerified
            ? 'All available rules for this scheme are verified and fresh.'
            : anyVerified
            ? 'Both verified/fresh and less-verified rules are available for this scheme.'
            : 'Rules exist, but guidance is illustrative or unverified.',
      );
    }).toList()..sort((a, b) => a.key.compareTo(b.key));

    const mapping = FieldAuthorityMapping();
    const mappedFields = [
      'name',
      'fatherName',
      'address',
      'accountNumber',
      'bankAccountNumber',
      'ifsc',
      'surveyNumber',
      'khasraNumber',
      'landRecordId',
    ];
    final fields = mappedFields.map((field) {
      final supported = mapping.supportsField(field);
      return RuleCoverageItem(
        key: field,
        status: supported
            ? RuleCoverageStatus.supported
            : RuleCoverageStatus.unsupported,
        description: supported
            ? 'This mismatch field is supported by the core comparison and action flow.'
            : 'This field is mapped for authority context but is not currently accepted for generated correction actions.',
      );
    }).toList();

    final documentTypes = DocumentType.values;
    final combinations = <RuleCoverageItem>[];
    for (var left = 0; left < documentTypes.length; left++) {
      for (var right = left + 1; right < documentTypes.length; right++) {
        final documents = [documentTypes[left], documentTypes[right]];
        final nameRoutes = routeRegistry.forComparison(
          field: 'name',
          documents: documents,
        );
        final addressRoutes = routeRegistry.forComparison(
          field: 'address',
          documents: documents,
        );
        final status = nameRoutes.isNotEmpty && addressRoutes.isNotEmpty
            ? RuleCoverageStatus.supported
            : nameRoutes.isNotEmpty || addressRoutes.isNotEmpty
            ? RuleCoverageStatus.partiallySupported
            : RuleCoverageStatus.unsupported;
        combinations.add(
          RuleCoverageItem(
            key: '${documentTypes[left].name}+${documentTypes[right].name}',
            status: status,
            description: status == RuleCoverageStatus.supported
                ? 'Name and address route guidance is available for this document pair.'
                : status == RuleCoverageStatus.partiallySupported
                ? 'Only partial route guidance is available for this document pair.'
                : 'No route guidance is currently established for this document pair.',
          ),
        );
      }
    }

    final missingSource = acceptedRules
        .where((rule) {
          return rule.sourceUrl.trim().isEmpty ||
              (rule.sourceName ?? '').trim().isEmpty ||
              rule.sourceFreshness == RuleSourceFreshness.missingSource;
        })
        .map((rule) {
          return RuleCoverageItem(
            key: rule.id,
            status: RuleCoverageStatus.unverified,
            description: 'Rule source metadata is missing or incomplete; guidance remains unverified.',
          );
        })
        .toList();

    final outdated = acceptedRules
        .where(
          (rule) =>
              rule.sourceFreshness == RuleSourceFreshness.verificationOutdated,
        )
        .map((rule) {
          return RuleCoverageItem(
            key: rule.id,
            status: RuleCoverageStatus.unverified,
            description: 'Verification exceeds the configured freshness policy and requires review.',
          );
        })
        .toList();

    final excluded = diagnostics
        .where(
          (diagnostic) =>
              diagnostic.status == RuleDiagnosticStatus.quarantined ||
              diagnostic.status == RuleDiagnosticStatus.rejected,
        )
        .map((diagnostic) {
          return RuleCoverageItem(
            key: diagnostic.ruleId ?? 'entry-${diagnostic.index}',
            status: RuleCoverageStatus.unverified,
            description: diagnostic.explanation,
          );
        })
        .toList();

    final stateSchemeCombinations = <RuleCoverageItem>[];
    for (final state in states) {
      for (final scheme in schemeItems) {
        final matchingRules = acceptedRules.where((rule) {
          final ruleStateId = LocationCatalog.canonicalStateId(
            rule.jurisdiction,
          );
          return ruleStateId == state.key && rule.scheme == scheme.key;
        });
        final matching = matchingRules.toList();
        final status = matching.isEmpty
            ? RuleCoverageStatus.noApplicableRules
            : matching.every(
                (rule) =>
                    !rule.isIllustrative &&
                    rule.sourceFreshness == RuleSourceFreshness.verified,
              )
            ? RuleCoverageStatus.supported
            : matching.any(
                (rule) =>
                    !rule.isIllustrative &&
                    rule.sourceFreshness == RuleSourceFreshness.verified,
              )
            ? RuleCoverageStatus.partiallySupported
            : matching.every((rule) => rule.isIllustrative)
            ? RuleCoverageStatus.unverified
            : RuleCoverageStatus.unverified;
        stateSchemeCombinations.add(
          RuleCoverageItem(
            key: '${state.key}:${scheme.key}',
            status: status,
            description: switch (status) {
              RuleCoverageStatus.supported =>
                'Verified rules are available for this state and scheme.',
              RuleCoverageStatus.partiallySupported =>
                'Both verified and illustrative rules are available.',
              RuleCoverageStatus.unverified =>
                'Only illustrative or unverified rules are available.',
              RuleCoverageStatus.unsupported =>
                'No validated rule is available for this state and scheme.',
              RuleCoverageStatus.noApplicableRules =>
                'No rule is configured for this state and scheme.',
            },
          ),
        );
      }
    }
    final unsupportedCombinations = stateSchemeCombinations
        .where(
          (item) =>
              item.status == RuleCoverageStatus.unsupported ||
              item.status == RuleCoverageStatus.noApplicableRules,
        )
        .toList();

    return RuleCoverageReport(
      states: states,
      schemes: schemeItems,
      fields: fields,
      documentCombinations: combinations,
      missingSourceMetadata: missingSource,
      outdatedSources: outdated,
      excludedRules: excluded,
      stateSchemeCombinations: stateSchemeCombinations,
      unsupportedStateSchemeCombinations: unsupportedCombinations,
    );
  }
}
