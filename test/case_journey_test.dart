import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/models/case_journey.dart';
import 'package:kaagaz_compiler/services/rejection_diagnosis_engine.dart';

void main() {
  test('missing previous-version type uses the correction document type', () {
    final correction = CorrectedDocumentRecord.fromJson({
      'id': 'correction-1',
      'type': DocumentType.bankPassbook.name,
      'previousVersion': <String, Object?>{},
    });

    expect(correction.previousVersion.type, DocumentType.bankPassbook);
  });

  test(
    'cases created before journey fields deserialize with an empty journey',
    () {
      final oldCaseJson = Map<String, dynamic>.from(
        BeneficiaryCase(
          id: 'legacy-case',
          beneficiaryName: 'Synthetic Applicant',
          district: 'Example District',
          createdAt: DateTime(2026, 1, 1),
        ).toJson(),
      )..remove('journey');

      final restored = BeneficiaryCase.fromJson(oldCaseJson);

      expect(restored.journey.rejectionReport, isNull);
      expect(restored.journey.events, isEmpty);
      expect(restored.journey.correctedDocuments, isEmpty);
    },
  );

  test(
    'reported rejection remains a possible finding until user-confirmed',
    () {
      final item = BeneficiaryCase(
        id: 'case-1',
        beneficiaryName: 'Synthetic Applicant',
        district: 'Example District',
        createdAt: DateTime(2026, 1, 1),
        journey: CaseJourney(
          rejectionReport: RejectionReport(
            reason: 'Synthetic example reason',
            message: 'Synthetic status text',
            status: RejectionReportStatus.reported,
            updatedAt: DateTime(2026, 1, 1),
          ),
        ),
      );

      final findings = const RejectionDiagnosisEngine().assess(item, const []);

      final reportedFinding = findings.singleWhere(
        (finding) => finding.status == DiagnosisFindingStatus.possibleProblem,
      );
      expect(reportedFinding.evidence, 'Synthetic example reason');
    },
  );

  test('pending portal handoff survives case serialization', () {
    final handoff = ExternalPortalHandoff(
      id: 'handoff-1',
      serviceName: 'UIDAI',
      host: 'myaadhaar.uidai.gov.in',
      startedAt: DateTime(2026, 12, 30),
    );
    final item = BeneficiaryCase(
      id: 'case-handoff',
      beneficiaryName: 'Synthetic Applicant',
      district: 'Example District',
      createdAt: DateTime(2026, 1, 1),
      journey: CaseJourney(pendingPortalHandoff: handoff),
    );

    final restored = BeneficiaryCase.fromJson(
      Map<String, dynamic>.from(item.toJson()),
    );

    expect(restored.journey.pendingPortalHandoff?.id, 'handoff-1');
    expect(
      restored.journey.pendingPortalHandoff?.host,
      'myaadhaar.uidai.gov.in',
    );
  });

  test('unavailable document is not classified as a confirmed problem', () {
    final item = BeneficiaryCase(
      id: 'case-2',
      beneficiaryName: 'Synthetic Applicant',
      district: 'Example District',
      createdAt: DateTime(2026, 1, 1),
      documents: {
        DocumentType.aadhaar: const DocumentRecord(
          type: DocumentType.aadhaar,
          status: DocumentStatus.unavailable,
        ),
      },
    );

    final findings = const RejectionDiagnosisEngine().assess(item, const []);

    expect(
      findings.any(
        (finding) =>
            finding.status == DiagnosisFindingStatus.informationUnavailable &&
            finding.evidence == DocumentType.aadhaar.key,
      ),
      isTrue,
    );
  });
}
