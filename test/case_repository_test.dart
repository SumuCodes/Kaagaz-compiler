import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/case_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('persists cases and original document values locally', () async {
    SharedPreferences.setMockInitialValues({});
    final item = BeneficiaryCase(
      id: 'local-case',
      beneficiaryName: 'Ramesh Kumar',
      district: 'Demo district',
      preferredLanguage: 'hi',
      createdAt: DateTime(2026, 1, 1),
      documents: {
        DocumentType.bankPassbook: DocumentRecord(
          type: DocumentType.bankPassbook,
          name: 'Ramesh K.',
          originalName: 'Ramesh K.',
          confirmed: true,
          status: DocumentStatus.unavailable,
        ),
      },
      completedActionIds: {'review_records'},
      mismatchReviews: {
        'comparison-key': const MismatchReview(
          decision: MismatchDecision.needsVerification,
          note: 'Check originals together',
        ),
      },
    );
    final repository = CaseRepository();

    await repository.saveCases([item]);
    final loaded = await repository.loadCases();

    expect(loaded.single.beneficiaryName, 'Ramesh Kumar');
    expect(loaded.single.preferredLanguage, 'hi');
    expect(
      loaded.single.documents[DocumentType.bankPassbook]!.originalName,
      'Ramesh K.',
    );
    expect(
      loaded.single.documents[DocumentType.bankPassbook]!.status,
      DocumentStatus.unavailable,
    );
    expect(loaded.single.completedActionIds, contains('review_records'));
    expect(
      loaded.single.mismatchReviews['comparison-key']?.decision,
      MismatchDecision.needsVerification,
    );
    expect(
      loaded.single.mismatchReviews['comparison-key']?.note,
      'Check originals together',
    );
  });

  test('legacy documents default to available status', () {
    final record = DocumentRecord.fromJson({
      'type': 'aadhaar',
      'name': 'Ramesh Kumar',
    });

    expect(record.status, DocumentStatus.available);
    expect(record.isReviewed, isFalse);
    expect(
      record.copyWith(status: DocumentStatus.notApplicable).isReviewed,
      isTrue,
    );
  });
}
