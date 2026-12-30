import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/models/government_scheme.dart';
import 'package:kaagaz_compiler/services/application_readiness_engine.dart';

void main() {
  const engine = ApplicationReadinessEngine();

  test(
    'unavailable and not-applicable documents are not counted as reviewed',
    () {
      final item = BeneficiaryCase(
        id: 'readiness-case',
        beneficiaryName: 'Synthetic Applicant',
        district: 'Example District',
        createdAt: DateTime(2026, 12, 30),
        documents: {
          DocumentType.aadhaar: const DocumentRecord(
            type: DocumentType.aadhaar,
            name: 'Synthetic Applicant',
            confirmed: true,
          ),
          DocumentType.bankPassbook: const DocumentRecord(
            type: DocumentType.bankPassbook,
            status: DocumentStatus.unavailable,
          ),
          DocumentType.khatauni: const DocumentRecord(
            type: DocumentType.khatauni,
            status: DocumentStatus.notApplicable,
          ),
        },
      );

      final report = engine.assess(item, const []);

      expect(report.reviewedDocumentCount, 1);
      expect(report.unavailableDocuments, [DocumentType.bankPassbook]);
      expect(report.notApplicableDocuments, [DocumentType.khatauni]);
      expect(report.canClaimApplicationReadiness, isFalse);
    },
  );

  test('returns green when configured mandatory documents are reviewed', () {
    final item = BeneficiaryCase(
      id: 'green-case',
      beneficiaryName: 'Applicant',
      district: 'District',
      createdAt: DateTime(2026, 12, 30),
      documents: {
        for (final type in DocumentType.values)
          type: DocumentRecord(type: type, name: 'Applicant', confirmed: true),
      },
    );
    const requirements = [
      SchemeDocumentRequirement(
        id: 'aadhaar',
        labelEn: 'Aadhaar',
        labelHi: 'Aadhaar',
        kind: SchemeRequirementKind.mandatory,
      ),
      SchemeDocumentRequirement(
        id: 'bank_passbook',
        labelEn: 'Passbook',
        labelHi: 'Passbook',
        kind: SchemeRequirementKind.mandatory,
      ),
      SchemeDocumentRequirement(
        id: 'khatauni',
        labelEn: 'Land record',
        labelHi: 'Land record',
        kind: SchemeRequirementKind.mandatory,
      ),
    ];
    final report = engine.assess(item, const [], requirements: requirements);
    expect(report.state, ReadinessState.green);
    expect(report.canClaimApplicationReadiness, isTrue);
  });

  test('keeps readiness grey until conditional applicability is decided', () {
    final item = BeneficiaryCase(
      id: 'conditional-case',
      beneficiaryName: 'Applicant',
      district: 'District',
      createdAt: DateTime(2026, 12, 30),
      documents: {
        for (final type in DocumentType.values)
          type: DocumentRecord(type: type, name: 'Applicant', confirmed: true),
      },
    );
    const requirements = [
      SchemeDocumentRequirement(
        id: 'income-proof',
        labelEn: 'Income proof',
        labelHi: 'Income proof',
        kind: SchemeRequirementKind.conditional,
      ),
    ];
    final report = engine.assess(item, const [], requirements: requirements);
    expect(report.state, ReadinessState.grey);
    expect(report.reasonCodes, contains('conditional_applicability_pending'));
  });
}
