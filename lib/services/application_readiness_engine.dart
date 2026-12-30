import '../models/beneficiary_case.dart';
import '../models/government_scheme.dart';
import 'mismatch_detector.dart';

enum ReadinessState {
  green,
  orange,
  grey,
  preparationRequired,
  correctionsPending,
  requirementsUnavailable,
}

class ApplicationReadinessReport {
  const ApplicationReadinessReport({
    required this.state,
    required this.requirementsConfigured,
    required this.reviewedDocumentCount,
    required this.documentCount,
    required this.unreviewedDocuments,
    required this.unavailableDocuments,
    required this.notApplicableDocuments,
    required this.unresolvedComparisons,
    required this.awaitingVerificationComparisons,
    this.evidencePendingDocuments = const [],
    this.evidenceMismatchedDocuments = const [],
    this.beneficiaryNameMismatches = const [],
    this.wrongDocumentDocuments = const [],
    this.reasonCodes = const [],
  });

  final ReadinessState state;
  final bool requirementsConfigured;
  final int reviewedDocumentCount;
  final int documentCount;
  final List<DocumentType> unreviewedDocuments;
  final List<DocumentType> unavailableDocuments;
  final List<DocumentType> notApplicableDocuments;
  final List<FieldComparison> unresolvedComparisons;
  final List<FieldComparison> awaitingVerificationComparisons;
  final List<DocumentType> evidencePendingDocuments;
  final List<DocumentType> evidenceMismatchedDocuments;
  final List<DocumentType> beneficiaryNameMismatches;
  final List<DocumentType> wrongDocumentDocuments;
  final List<String> reasonCodes;

  bool get canClaimApplicationReadiness => state == ReadinessState.green;
  bool get isGreen => canClaimApplicationReadiness;
}

class ApplicationReadinessEngine {
  const ApplicationReadinessEngine();

  ApplicationReadinessReport assess(
    BeneficiaryCase item,
    List<FieldComparison> comparisons, {
    List<SchemeDocumentRequirement> requirements = const [],
  }) {
    final configured = requirements.isNotEmpty;
    final mandatory = requirements.where(
      (r) => r.kind == SchemeRequirementKind.mandatory,
    );
    final requiredTypes = configured
        ? mandatory
              .map(_documentTypeForRequirement)
              .whereType<DocumentType>()
              .toSet()
        : DocumentType.values.toSet();
    final unsupportedMandatoryRequirements = configured
        ? mandatory
              .where((value) => _documentTypeForRequirement(value) == null)
              .length
        : 0;
    final unreviewedDocuments = requiredTypes
        .where((type) {
          final record = item.documents[type];
          return record == null || !record.isReviewed;
        })
        .toList(growable: false);
    final unresolved = <FieldComparison>[];
    final awaitingVerification = <FieldComparison>[];
    final evidencePendingDocuments = <DocumentType>[];
    final evidenceMismatchedDocuments = <DocumentType>[];
    final beneficiaryNameMismatches = <DocumentType>[];
    final wrongDocumentDocuments = <DocumentType>[];
    for (final type in requiredTypes) {
      final record = item.documents[type];
      if (record == null) continue;
      switch (record.extractionStatus) {
        case 'pendingReview':
        case 'notAttached':
          evidencePendingDocuments.add(type);
        case 'manualConfirmed':
        case 'matched':
          break;
        case 'mismatch':
          evidenceMismatchedDocuments.add(type);
          beneficiaryNameMismatches.add(type);
        case 'wrongDocument':
          wrongDocumentDocuments.add(type);
          evidenceMismatchedDocuments.add(type);
        default:
          break;
      }
    }
    for (final comparison in comparisons.where(
      (value) => value.needsAttention,
    )) {
      final review = item.mismatchReviews[comparison.reviewKey];
      if (review?.decision == MismatchDecision.needsVerification &&
          review?.isStale == false) {
        awaitingVerification.add(comparison);
      } else if (review == null ||
          review.isStale ||
          review.decision == MismatchDecision.unresolved) {
        unresolved.add(comparison);
      }
    }

    final unavailable = requiredTypes
        .where(
          (type) => item.documents[type]?.status == DocumentStatus.unavailable,
        )
        .toList(growable: false);
    final notApplicable = requiredTypes
        .where(
          (type) =>
              item.documents[type]?.status == DocumentStatus.notApplicable,
        )
        .toList(growable: false);
    final reasons = <String>[];
    if (!configured) reasons.add('requirements_not_configured');
    if (unsupportedMandatoryRequirements > 0) {
      reasons.add('unsupported_mandatory_requirement');
    }
    if (unreviewedDocuments.isNotEmpty) {
      reasons.add('required_documents_incomplete');
    }
    if (unavailable.isNotEmpty) reasons.add('required_documents_unavailable');
    if (evidencePendingDocuments.isNotEmpty) {
      reasons.add('uploaded_evidence_pending');
    }
    if (evidenceMismatchedDocuments.isNotEmpty) {
      reasons.add('uploaded_evidence_mismatch');
    }
    if (wrongDocumentDocuments.isNotEmpty) {
      reasons.add('wrong_document_uploaded');
    }
    if (beneficiaryNameMismatches.isNotEmpty) {
      reasons.add('beneficiary_name_mismatch');
    }
    final conditionalRequirements = configured
        ? requirements
              .where((r) => r.kind == SchemeRequirementKind.conditional)
              .toList(growable: false)
        : const <SchemeDocumentRequirement>[];
    final conditionalApplicabilityPending =
        configured &&
        conditionalRequirements.any(
          (requirement) =>
              !item.conditionalApplicability.containsKey(requirement.id),
        );
    if (conditionalApplicabilityPending) {
      reasons.add('conditional_applicability_pending');
    }
    if (unresolved.isNotEmpty) reasons.add('manual_review_pending');
    if (awaitingVerification.isNotEmpty) {
      reasons.add('correction_verification_pending');
    }
    final state =
        unsupportedMandatoryRequirements > 0 ||
            unresolved.isNotEmpty ||
            evidenceMismatchedDocuments.isNotEmpty ||
            wrongDocumentDocuments.isNotEmpty ||
            beneficiaryNameMismatches.isNotEmpty ||
            conditionalApplicabilityPending
        ? ReadinessState.grey
        : unreviewedDocuments.isNotEmpty ||
              unavailable.isNotEmpty ||
              awaitingVerification.isNotEmpty ||
              evidencePendingDocuments.isNotEmpty ||
              !configured
        ? ReadinessState.orange
        : ReadinessState.green;
    return ApplicationReadinessReport(
      state: state,
      requirementsConfigured: configured,
      reviewedDocumentCount: requiredTypes
          .where(
            (type) =>
                item.documents[type]?.reviewState ==
                DocumentReviewState.reviewed,
          )
          .length,
      documentCount: requiredTypes.length,
      unreviewedDocuments: unreviewedDocuments.toList(growable: false),
      unavailableDocuments: unavailable,
      notApplicableDocuments: notApplicable,
      unresolvedComparisons: unresolved,
      awaitingVerificationComparisons: awaitingVerification,
      evidencePendingDocuments: evidencePendingDocuments,
      evidenceMismatchedDocuments: evidenceMismatchedDocuments,
      beneficiaryNameMismatches: beneficiaryNameMismatches,
      wrongDocumentDocuments: wrongDocumentDocuments,
      reasonCodes: reasons,
    );
  }

  DocumentType? _documentTypeForRequirement(
    SchemeDocumentRequirement requirement,
  ) {
    const mapping = <String, DocumentType>{
      'aadhaar': DocumentType.aadhaar,
      'identity': DocumentType.aadhaar,
      'bank_passbook': DocumentType.bankPassbook,
      'bankPassbook': DocumentType.bankPassbook,
      'khatauni': DocumentType.khatauni,
      'land_record': DocumentType.khatauni,
    };
    for (final value in [requirement.id, ...requirement.acceptedTypes]) {
      final type = mapping[value];
      if (type != null) return type;
    }
    return null;
  }
}
