import '../models/beneficiary_case.dart';
import '../models/case_journey.dart';
import 'mismatch_detector.dart';

enum DiagnosisFindingStatus {
  confirmedProblem,
  possibleProblem,
  informationUnavailable,
  notDetected,
  dismissedByUser,
  resolved,
  awaitingExternalVerification,
}

class DiagnosisFinding {
  const DiagnosisFinding({
    required this.status,
    required this.titleKey,
    required this.evidence,
    required this.uncertainty,
    this.fieldKey,
  });

  final DiagnosisFindingStatus status;
  final String titleKey;
  final String evidence;
  final String uncertainty;
  final String? fieldKey;
}

class RejectionDiagnosisEngine {
  const RejectionDiagnosisEngine();

  List<DiagnosisFinding> assess(
    BeneficiaryCase item,
    List<FieldComparison> comparisons,
  ) {
    final findings = <DiagnosisFinding>[];
    final report = item.journey.rejectionReport;
    if (report != null && report.reason.trim().isNotEmpty) {
      final status = switch (report.status) {
        RejectionReportStatus.confirmedByUser =>
          DiagnosisFindingStatus.confirmedProblem,
        RejectionReportStatus.resolved =>
          DiagnosisFindingStatus.resolved,
        RejectionReportStatus.awaitingExternalVerification =>
          DiagnosisFindingStatus.awaitingExternalVerification,
        RejectionReportStatus.reported ||
        RejectionReportStatus.investigating =>
          DiagnosisFindingStatus.possibleProblem,
      };
      findings.add(
        DiagnosisFinding(
          status: status,
          titleKey: switch (status) {
            DiagnosisFindingStatus.confirmedProblem => 'findingUserConfirmed',
            DiagnosisFindingStatus.resolved => 'findingResolvedByUser',
            DiagnosisFindingStatus.awaitingExternalVerification =>
              'findingAwaitingVerification',
            _ => 'findingUserReported',
          },
          evidence: report.reason,
          uncertainty: 'rejectionTextNotAutomaticallyInterpreted',
        ),
      );
    }

    for (final type in DocumentType.values) {
      final record = item.documents[type];
      if (record != null && record.status != DocumentStatus.unavailable) {
        continue;
      }
      findings.add(
        DiagnosisFinding(
          status: DiagnosisFindingStatus.informationUnavailable,
          titleKey: 'findingInformationUnavailable',
          evidence: type.key,
          uncertainty: 'findingUnavailableDoesNotMeanFailure',
        ),
      );
    }

    for (final comparison in comparisons.where((value) => value.needsAttention)) {
      final review = item.mismatchReviews[comparison.reviewKey];
      final status = switch (review?.decision) {
        MismatchDecision.needsVerification =>
          DiagnosisFindingStatus.awaitingExternalVerification,
        MismatchDecision.acceptVariation => DiagnosisFindingStatus.resolved,
        MismatchDecision.dismiss => DiagnosisFindingStatus.dismissedByUser,
        _ => DiagnosisFindingStatus.possibleProblem,
      };
      findings.add(
        DiagnosisFinding(
          status: status,
          titleKey: switch (review?.decision) {
            MismatchDecision.needsVerification =>
              'findingAwaitingVerification',
            MismatchDecision.acceptVariation => 'findingReviewedVariation',
            MismatchDecision.dismiss => 'findingDismissedByUser',
            _ => 'findingPossible',
          },
          evidence:
              '${comparison.leftDocument.name}: ${comparison.leftValue} · '
              '${comparison.rightDocument.name}: ${comparison.rightValue}',
          uncertainty: 'findingNotProof',
          fieldKey: comparison.field,
        ),
      );
    }

    if (findings.isEmpty) {
      findings.add(
        DiagnosisFinding(
          status: DiagnosisFindingStatus.notDetected,
          titleKey: 'noPossibleFindings',
          evidence: '',
          uncertainty: 'findingNotProof',
        ),
      );
    }
    return findings;
  }
}
