import '../models/location.dart';
import 'correction_planner.dart';
import 'rule_provenance.dart';

enum RuleDiagnosticStatus { accepted, quarantined, rejected }

enum RuleDiagnosticSeverity { info, warning, error }

enum RuleDiagnosticCategory {
  acceptedRule,
  malformedJson,
  malformedEntry,
  missingField,
  invalidType,
  emptyValue,
  invalidContext,
  duplicateId,
  missingPrerequisite,
  selfDependency,
  dependencyCycle,
  invalidPriority,
  invalidVerificationStatus,
  invalidDate,
  unverifiedContext,
  unexpectedField,
  missingSourceMetadata,
  outdatedVerification,
  assetLoadFailure,
}

class RuleDiagnostic {
  const RuleDiagnostic({
    required this.index,
    this.ruleId,
    this.field,
    required this.category,
    required this.explanation,
    required this.status,
  });

  final int index;
  final String? ruleId;
  final String? field;
  final RuleDiagnosticCategory category;
  final String explanation;
  final RuleDiagnosticStatus status;

  RuleDiagnosticSeverity get severity => switch (status) {
    RuleDiagnosticStatus.accepted => RuleDiagnosticSeverity.info,
    RuleDiagnosticStatus.quarantined => RuleDiagnosticSeverity.warning,
    RuleDiagnosticStatus.rejected => RuleDiagnosticSeverity.error,
  };

  Map<String, Object?> toJson() => {
    'index': index,
    'ruleId': ruleId,
    'field': field,
    'category': category.name,
    'explanation': explanation,
    'status': status.name,
    'severity': severity.name,
  };
}

class RuleLoadResult {
  const RuleLoadResult({required this.rules, required this.diagnostics});

  final List<PlannerAction> rules;
  final List<RuleDiagnostic> diagnostics;
}

class RuleLoadException implements Exception {
  const RuleLoadException(this.message);

  final String message;

  @override
  String toString() => message;
}

class RuleValidationService {
  const RuleValidationService({
    this.freshnessPolicy = const RuleFreshnessPolicy(),
  });

  final RuleFreshnessPolicy freshnessPolicy;

  RuleLoadResult validateEntries(List<dynamic> entries) {
    final diagnostics = <RuleDiagnostic>[];
    final parsed = <_ParsedRule>[];
    final rawIdIndices = <String, List<int>>{};
    const knownFields = {
      'id',
      'jurisdiction',
      'scheme',
      'relevant_document',
      'description',
      'description_hi',
      'prerequisites',
      'office',
      'office_hi',
      'preparation',
      'preparation_hi',
      'source_url',
      'source_name',
      'rule_version',
      'source_disclaimer',
      'effective_date',
      'last_verified',
      'verification_status',
      'priority',
    };

    for (var index = 0; index < entries.length; index++) {
      final entry = entries[index];
      if (entry is! Map) {
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            category: RuleDiagnosticCategory.malformedEntry,
            explanation: 'Rule entry must be a JSON object.',
            status: RuleDiagnosticStatus.rejected,
          ),
        );
        continue;
      }

      if (entry.keys.any((key) => key is! String)) {
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            category: RuleDiagnosticCategory.malformedEntry,
            explanation: 'Rule object keys must all be strings.',
            status: RuleDiagnosticStatus.quarantined,
          ),
        );
        continue;
      }
      final json = Map<String, dynamic>.from(entry);
      final ruleId = _optionalString(json, 'id');
      if (ruleId != null && ruleId.trim().isNotEmpty) {
        rawIdIndices.putIfAbsent(ruleId, () => []).add(index);
      }
      var valid = true;
      for (final field in json.keys.where(
        (field) => !knownFields.contains(field),
      )) {
        valid = false;
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            field: field,
            category: RuleDiagnosticCategory.unexpectedField,
            explanation: 'Unknown rule field "$field".',
            status: RuleDiagnosticStatus.quarantined,
          ),
        );
      }

      for (final field in const [
        'id',
        'jurisdiction',
        'scheme',
        'relevant_document',
        'description',
        'description_hi',
        'prerequisites',
        'office',
        'office_hi',
        'preparation',
        'preparation_hi',
        'verification_status',
        'priority',
      ]) {
        if (!json.containsKey(field)) {
          valid = false;
          diagnostics.add(
            RuleDiagnostic(
              index: index,
              ruleId: ruleId,
              field: field,
              category: RuleDiagnosticCategory.missingField,
              explanation: 'Required field "$field" is missing.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
        }
      }

      final stringFields = const [
        'id',
        'jurisdiction',
        'scheme',
        'relevant_document',
        'description',
        'description_hi',
        'office',
        'office_hi',
        'preparation',
        'preparation_hi',
        'source_url',
        'verification_status',
      ];
      for (final field in stringFields) {
        if (!json.containsKey(field) || field == 'source_url') continue;
        final value = json[field];
        if (value is! String) {
          valid = false;
          diagnostics.add(
            RuleDiagnostic(
              index: index,
              ruleId: ruleId,
              field: field,
              category: RuleDiagnosticCategory.invalidType,
              explanation: 'Field "$field" must be a string.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
        } else if (value.trim().isEmpty) {
          valid = false;
          diagnostics.add(
            RuleDiagnostic(
              index: index,
              ruleId: ruleId,
              field: field,
              category: RuleDiagnosticCategory.emptyValue,
              explanation: 'Field "$field" must not be empty.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
        }
      }

      if (json.containsKey('source_url') &&
          json['source_url'] is! String &&
          json['source_url'] != null) {
        valid = false;
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            field: 'source_url',
            category: RuleDiagnosticCategory.invalidType,
            explanation: 'Field "source_url" must be a string or null.',
            status: RuleDiagnosticStatus.quarantined,
          ),
        );
      }
      if (json.containsKey('source_url') &&
          json['source_url'] is String &&
          (json['source_url'] as String).trim().isEmpty) {
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            field: 'source_url',
            category: RuleDiagnosticCategory.missingSourceMetadata,
            explanation: 'Source URL is blank; provenance is missing and guidance must remain unverified.',
            status: RuleDiagnosticStatus.accepted,
          ),
        );
      }
      if ([
        'source_name',
        'source_url',
        'rule_version',
        'source_disclaimer',
      ].any(
        (field) =>
            json[field] is! String || (json[field] as String).trim().isEmpty,
      )) {
        final verified = json['verification_status'] == 'verified';
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            field: 'source_name/source_url/rule_version/source_disclaimer',
            category: RuleDiagnosticCategory.missingSourceMetadata,
            explanation: verified
                ? 'Verified guidance requires complete source metadata.'
                : 'Source metadata is incomplete; guidance remains unverified.',
            status: verified
                ? RuleDiagnosticStatus.quarantined
                : RuleDiagnosticStatus.accepted,
          ),
        );
        if (verified) valid = false;
      }

      final prerequisites = json['prerequisites'];
      if (prerequisites is! List && json.containsKey('prerequisites')) {
        valid = false;
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            field: 'prerequisites',
            category: RuleDiagnosticCategory.invalidType,
            explanation: 'Field "prerequisites" must be an array of strings.',
            status: RuleDiagnosticStatus.quarantined,
          ),
        );
      } else if (prerequisites is List) {
        for (final prerequisite in prerequisites) {
          if (prerequisite is! String) {
            valid = false;
            diagnostics.add(
              RuleDiagnostic(
                index: index,
                ruleId: ruleId,
                field: 'prerequisites',
                category: RuleDiagnosticCategory.invalidType,
                explanation: 'Every prerequisite must be a rule ID string.',
                status: RuleDiagnosticStatus.quarantined,
              ),
            );
            break;
          }
        }
      }

      final priority = json['priority'];
      if (priority is! int) {
        valid = false;
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            field: 'priority',
            category: RuleDiagnosticCategory.invalidPriority,
            explanation: 'Field "priority" must be an integer.',
            status: RuleDiagnosticStatus.quarantined,
          ),
        );
      } else if (priority < 0) {
        valid = false;
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            field: 'priority',
            category: RuleDiagnosticCategory.invalidPriority,
            explanation: 'Field "priority" must be zero or greater.',
            status: RuleDiagnosticStatus.quarantined,
          ),
        );
      }

      final verificationStatus = json['verification_status'];
      if (verificationStatus is String &&
          RuleVerificationStatusJson.tryParse(verificationStatus) == null) {
        valid = false;
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            field: 'verification_status',
            category: RuleDiagnosticCategory.invalidVerificationStatus,
            explanation: 'verification_status must be verified, illustrative_demo, synthetic_fixture, manual_review, or unverified.',
            status: RuleDiagnosticStatus.quarantined,
          ),
        );
      }

      for (final field in const ['effective_date', 'last_verified']) {
        if (!json.containsKey(field) || json[field] == null) continue;
        if (json[field] is! String) {
          valid = false;
          diagnostics.add(
            RuleDiagnostic(
              index: index,
              ruleId: ruleId,
              field: field,
              category: RuleDiagnosticCategory.invalidType,
              explanation: 'Field "$field" must be an ISO date string or null.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
        } else if (!_validIsoDate(json[field] as String)) {
          valid = false;
          diagnostics.add(
            RuleDiagnostic(
              index: index,
              ruleId: ruleId,
              field: field,
              category: RuleDiagnosticCategory.invalidDate,
              explanation:
                  'Field "$field" must be a valid YYYY-MM-DD ISO date.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
        }
      }

      if (json['effective_date'] is String) {
        final effectiveDate = DateTime.tryParse(
          json['effective_date'] as String,
        );
        final referenceTime = freshnessPolicy.referenceTime ?? DateTime.now();
        if (effectiveDate != null && effectiveDate.isAfter(referenceTime)) {
          valid = false;
          diagnostics.add(
            RuleDiagnostic(
              index: index,
              ruleId: ruleId,
              field: 'effective_date',
              category: RuleDiagnosticCategory.invalidDate,
              explanation: 'Effective date cannot be in the future.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
        }
      }

      for (final field in const [
        'source_name',
        'rule_version',
        'source_disclaimer',
      ]) {
        if (!json.containsKey(field) || json[field] == null) continue;
        if (json[field] is! String) {
          valid = false;
          diagnostics.add(
            RuleDiagnostic(
              index: index,
              ruleId: ruleId,
              field: field,
              category: RuleDiagnosticCategory.invalidType,
              explanation: 'Field "$field" must be a string or null.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
        } else if ((json[field] as String).trim().isEmpty) {
          valid = false;
          diagnostics.add(
            RuleDiagnostic(
              index: index,
              ruleId: ruleId,
              field: field,
              category: RuleDiagnosticCategory.emptyValue,
              explanation: 'Field "$field" must not be blank.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
        }
      }

      final jurisdiction = json['jurisdiction'];
      if (jurisdiction is String &&
          jurisdiction.trim().isNotEmpty &&
          !_validJurisdiction(jurisdiction)) {
        valid = false;
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            field: 'jurisdiction',
            category: RuleDiagnosticCategory.invalidContext,
            explanation: 'Jurisdiction is not a recognized Indian state or union territory name or ID.',
            status: RuleDiagnosticStatus.quarantined,
          ),
        );
      }
      final canonicalJurisdiction = jurisdiction is String
          ? LocationCatalog.canonicalStateId(jurisdiction)
          : '';
      if (canonicalJurisdiction.isEmpty &&
          jurisdiction is String &&
          jurisdiction.trim().isNotEmpty) {
        valid = false;
      }

      final sourceName = json['source_name'] is String
          ? json['source_name'] as String
          : '';
      final sourceUrl = json['source_url'] is String
          ? json['source_url'] as String
          : '';
      final ruleVersion = json['rule_version'] is String
          ? json['rule_version'] as String
          : '';
      final sourceDisclaimer = json['source_disclaimer'] is String
          ? json['source_disclaimer'] as String
          : '';
      final lastVerified = json['last_verified'] is String
          ? json['last_verified'] as String
          : null;
      final freshness = freshnessPolicy.evaluate(
        verificationStatus: json['verification_status'] is String
            ? json['verification_status'] as String
            : 'unverified',
        sourceName: sourceName,
        sourceUrl: sourceUrl,
        lastVerified: lastVerified,
        ruleVersion: ruleVersion,
        sourceDisclaimer: sourceDisclaimer,
      );
      if (lastVerified != null) {
        final verifiedDate = DateTime.tryParse(lastVerified);
        final referenceTime = freshnessPolicy.referenceTime ?? DateTime.now();
        if (verifiedDate != null && verifiedDate.isAfter(referenceTime)) {
          valid = false;
          diagnostics.add(
            RuleDiagnostic(
              index: index,
              ruleId: ruleId,
              field: 'last_verified',
              category: RuleDiagnosticCategory.invalidDate,
              explanation: 'Verification date cannot be in the future.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
        }
      }
      if (json['scheme'] is String &&
          (json['scheme'] as String).trim().isNotEmpty) {
        final scheme = (json['scheme'] as String).trim();
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            field: 'scheme',
            category: RuleDiagnosticCategory.unverifiedContext,
            explanation:
                'Scheme identifier "$scheme" is unverified; no authoritative scheme catalog is available.',
            status: RuleDiagnosticStatus.accepted,
          ),
        );
      }
      if (freshness == RuleSourceFreshness.missingSource) {
        if (json['verification_status'] == 'verified') {
          valid = false;
          diagnostics.add(
            RuleDiagnostic(
              index: index,
              ruleId: ruleId,
              field: 'source_name/source_url/rule_version/source_disclaimer/last_verified',
              category: RuleDiagnosticCategory.missingSourceMetadata,
              explanation: 'Verified guidance requires a source name, HTTPS source URL, rule version, source disclaimer, and last verification date.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
        } else {
          diagnostics.add(
            RuleDiagnostic(
              index: index,
              ruleId: ruleId,
              field: 'source',
              category: RuleDiagnosticCategory.missingSourceMetadata,
              explanation:
                  'Source metadata is incomplete; guidance remains unverified.',
              status: RuleDiagnosticStatus.accepted,
            ),
          );
        }
      } else if (freshness == RuleSourceFreshness.verificationOutdated) {
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            field: 'last_verified',
            category: RuleDiagnosticCategory.outdatedVerification,
            explanation: 'The verification date exceeds the configured freshness policy and requires review.',
            status: RuleDiagnosticStatus.accepted,
          ),
        );
      }

      if (!valid) continue;

      try {
        final action = PlannerAction(
          id: json['id'] as String,
          description: json['description'] as String,
          descriptionHi: json['description_hi'] as String,
          jurisdiction: canonicalJurisdiction.isNotEmpty
              ? canonicalJurisdiction
              : (json['jurisdiction'] as String).trim(),
          scheme: (json['scheme'] as String).trim(),
          relevantDocument: json['relevant_document'] as String,
          prerequisites: List<String>.from(json['prerequisites'] as List),
          office: json['office'] as String,
          officeHi: json['office_hi'] as String,
          preparation: json['preparation'] as String,
          preparationHi: json['preparation_hi'] as String,
          sourceUrl: json['source_url'] as String? ?? '',
          effectiveDate: json['effective_date'] as String?,
          lastVerified: json['last_verified'] as String?,
          priority: json['priority'] as int,
          sourceName: json['source_name'] as String?,
          ruleVersion: json['rule_version'] as String?,
          sourceDisclaimer: json['source_disclaimer'] as String?,
          sourceVerificationStatus: json['verification_status'] as String,
          verificationStatus:
              freshness == RuleSourceFreshness.verificationOutdated
              ? 'unverified'
              : json['verification_status'] as String,
          sourceFreshness: freshness,
        );
        parsed.add(_ParsedRule(index: index, action: action));
      } on Object catch (error) {
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: ruleId,
            category: RuleDiagnosticCategory.invalidType,
            explanation: 'Rule could not be parsed safely: $error',
            status: RuleDiagnosticStatus.quarantined,
          ),
        );
      }
    }

    final duplicateIds = rawIdIndices.entries
        .where((entry) => entry.value.length > 1)
        .map((entry) => entry.key)
        .toSet();
    for (final id in duplicateIds) {
      for (final index in rawIdIndices[id]!) {
        diagnostics.add(
          RuleDiagnostic(
            index: index,
            ruleId: id,
            field: 'id',
            category: RuleDiagnosticCategory.duplicateId,
            explanation:
                'Rule ID "$id" is duplicated; all matching rules were quarantined.',
            status: RuleDiagnosticStatus.quarantined,
          ),
        );
      }
    }

    var validParsed = parsed
        .where((item) => !duplicateIds.contains(item.action.id))
        .toList(growable: true);
    final validIds = validParsed.map((item) => item.action.id).toSet();

    for (final parsedRule in validParsed.toList()) {
      for (final prerequisite in parsedRule.action.prerequisites) {
        if (!validIds.contains(prerequisite)) {
          diagnostics.add(
            RuleDiagnostic(
              index: parsedRule.index,
              ruleId: parsedRule.action.id,
              field: 'prerequisites',
              category: RuleDiagnosticCategory.missingPrerequisite,
              explanation:
                  'Prerequisite "$prerequisite" is missing or invalid.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
          validParsed.remove(parsedRule);
          break;
        }
        if (prerequisite == parsedRule.action.id) {
          diagnostics.add(
            RuleDiagnostic(
              index: parsedRule.index,
              ruleId: parsedRule.action.id,
              field: 'prerequisites',
              category: RuleDiagnosticCategory.selfDependency,
              explanation: 'A rule cannot depend on itself.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
          validParsed.remove(parsedRule);
          break;
        }
      }
    }

    validParsed = _removeCycleComponents(validParsed, diagnostics);

    validParsed = _removeDependentsOfRemovedRules(
      validParsed,
      parsed,
      diagnostics,
    );

    for (final parsedRule in validParsed) {
      diagnostics.add(
        RuleDiagnostic(
          index: parsedRule.index,
          ruleId: parsedRule.action.id,
          category: RuleDiagnosticCategory.acceptedRule,
          explanation: 'Rule accepted.',
          status: RuleDiagnosticStatus.accepted,
        ),
      );
    }

    return RuleLoadResult(
      rules: validParsed.map((item) => item.action).toList(growable: false),
      diagnostics: diagnostics,
    );
  }

  List<_ParsedRule> _removeCycleComponents(
    List<_ParsedRule> rules,
    List<RuleDiagnostic> diagnostics,
  ) {
    final remaining = [...rules];
    final cyclicIds = <String>{};
    final byId = {for (final rule in remaining) rule.action.id: rule};
    final state = <String, int>{};
    final stack = <String>[];
    void visit(String id) {
      final current = state[id] ?? 0;
      if (current == 2) return;
      if (current == 1) {
        final start = stack.lastIndexOf(id);
        if (start >= 0) cyclicIds.addAll(stack.sublist(start));
        return;
      }
      state[id] = 1;
      stack.add(id);
      for (final prerequisite in byId[id]!.action.prerequisites) {
        visit(prerequisite);
      }
      stack.removeLast();
      state[id] = 2;
    }

    for (final id in byId.keys) {
      visit(id);
    }

    if (cyclicIds.isEmpty) return remaining;
    for (final rule
        in remaining
            .where((item) => cyclicIds.contains(item.action.id))
            .toList()) {
      diagnostics.add(
        RuleDiagnostic(
          index: rule.index,
          ruleId: rule.action.id,
          field: 'prerequisites',
          category: RuleDiagnosticCategory.dependencyCycle,
          explanation: 'Rule participates in a prerequisite dependency cycle.',
          status: RuleDiagnosticStatus.quarantined,
        ),
      );
    }
    return remaining
        .where((item) => !cyclicIds.contains(item.action.id))
        .toList(growable: false);
  }

  List<_ParsedRule> _removeDependentsOfRemovedRules(
    List<_ParsedRule> valid,
    List<_ParsedRule> original,
    List<RuleDiagnostic> diagnostics,
  ) {
    var remaining = [...valid];
    final removedIds = original
        .map((item) => item.action.id)
        .where((id) => remaining.every((item) => item.action.id != id))
        .toSet();
    var changed = true;
    while (changed) {
      changed = false;
      for (final rule in remaining.toList()) {
        if (rule.action.prerequisites.any(removedIds.contains)) {
          diagnostics.add(
            RuleDiagnostic(
              index: rule.index,
              ruleId: rule.action.id,
              field: 'prerequisites',
              category: RuleDiagnosticCategory.missingPrerequisite,
              explanation: 'Rule depends on a quarantined rule and was also quarantined.',
              status: RuleDiagnosticStatus.quarantined,
            ),
          );
          remaining.remove(rule);
          removedIds.add(rule.action.id);
          changed = true;
        }
      }
    }
    return remaining;
  }

  bool _validIsoDate(String value) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
    if (match == null) return false;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final date = DateTime.tryParse(
      '${match.group(1)}-${match.group(2)}-${match.group(3)}',
    );
    return date != null &&
        date.year == year &&
        date.month == month &&
        date.day == day;
  }

  bool _validJurisdiction(String jurisdiction) {
    return LocationCatalog.canonicalStateId(jurisdiction).isNotEmpty;
  }

  String? _optionalString(Map<String, dynamic> json, String field) {
    final value = json[field];
    return value is String ? value : null;
  }
}

class _ParsedRule {
  const _ParsedRule({required this.index, required this.action});

  final int index;
  final PlannerAction action;
}
