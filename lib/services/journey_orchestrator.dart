import '../models/beneficiary_case.dart';
import '../models/case_journey.dart';
import '../models/government_scheme.dart';
import 'application_readiness_engine.dart';
import 'mismatch_detector.dart';

class JourneyRecommendation {
  const JourneyRecommendation({required this.stage, required this.action});

  final JourneyStage stage;
  final String action;
}

/// Derives the user's next preparation step without duplicating domain engines.
class JourneyOrchestrator {
  const JourneyOrchestrator();

  JourneyRecommendation recommend(
    BeneficiaryCase item, {
    GovernmentScheme? scheme,
    List<FieldComparison> comparisons = const [],
  }) {
    if (item.schemeId == null && item.scheme.trim().isEmpty) {
      return const JourneyRecommendation(
        stage: JourneyStage.selectScheme,
        action: 'Select a government scheme',
      );
    }
    if (scheme == null) {
      return const JourneyRecommendation(
        stage: JourneyStage.reviewRequirements,
        action: 'Review scheme requirements',
      );
    }
    final required = scheme.documentRequirements
        .where((value) => value.kind == SchemeRequirementKind.mandatory)
        .toList(growable: false);
    final missing = required.where((requirement) {
      final type = _typeFor(requirement);
      final record = type == null ? null : item.documents[type];
      return record == null || !record.isReviewed;
    });
    if (missing.isNotEmpty) {
      return const JourneyRecommendation(
        stage: JourneyStage.uploadDocuments,
        action: 'Upload required documents',
      );
    }
    if (comparisons.any((value) => value.needsAttention)) {
      return const JourneyRecommendation(
        stage: JourneyStage.verifyConsistency,
        action: 'Resolve document discrepancies',
      );
    }
    final report = const ApplicationReadinessEngine().assess(
      item,
      comparisons,
      requirements: scheme.documentRequirements,
    );
    if (!report.isGreen) {
      return const JourneyRecommendation(
        stage: JourneyStage.finalVerification,
        action: 'Run final verification',
      );
    }
    return const JourneyRecommendation(
      stage: JourneyStage.ready,
      action: 'Proceed to the official portal',
    );
  }

  DocumentType? _typeFor(SchemeDocumentRequirement requirement) {
    const mapping = <String, DocumentType>{
      'aadhaar': DocumentType.aadhaar,
      'identity': DocumentType.aadhaar,
      'bank_passbook': DocumentType.bankPassbook,
      'bankPassbook': DocumentType.bankPassbook,
      'khatauni': DocumentType.khatauni,
      'land_record': DocumentType.khatauni,
    };
    for (final value in [requirement.id, ...requirement.acceptedTypes]) {
      if (mapping[value] != null) return mapping[value];
    }
    return null;
  }
}
