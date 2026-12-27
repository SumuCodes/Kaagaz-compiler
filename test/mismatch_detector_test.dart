import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/mismatch_detector.dart';

void main() {
  const detector = MismatchDetector();

  test(
    'normalizes case, punctuation, whitespace, and supported Hindi names',
    () {
      expect(detector.normalizeName('  RAMESH,  K. '), 'ramesh k');
      final hindiName = String.fromCharCodes([
        0x0930,
        0x092E,
        0x0947,
        0x0936,
        0x20,
        0x0915,
        0x0941,
        0x092E,
        0x093E,
        0x0930,
      ]);
      expect(detector.normalizeName(hindiName), 'ramesh kumar');
    },
  );

  test('distinguishes exact and formatting-normalized matches', () {
    final exact = detector.compareValues(
      field: 'name',
      leftDocument: DocumentType.aadhaar,
      rightDocument: DocumentType.bankPassbook,
      leftValue: 'Ramesh Kumar',
      rightValue: 'Ramesh Kumar',
    );
    final normalized = detector.compareValues(
      field: 'name',
      leftDocument: DocumentType.aadhaar,
      rightDocument: DocumentType.bankPassbook,
      leftValue: 'RAMESH, KUMAR',
      rightValue: 'Ramesh Kumar',
    );
    expect(exact.category, MatchCategory.exact);
    expect(normalized.category, MatchCategory.normalized);
    expect(exact.needsAttention, isFalse);
  });

  test('flags abbreviation and transliteration as possible variations', () {
    final abbreviation = detector.compareValues(
      field: 'name',
      leftDocument: DocumentType.aadhaar,
      rightDocument: DocumentType.bankPassbook,
      leftValue: 'Ramesh Kumar',
      rightValue: 'Ramesh K.',
    );
    final hindiName = String.fromCharCodes([
      0x0930,
      0x092E,
      0x0947,
      0x0936,
      0x20,
      0x0915,
      0x0941,
      0x092E,
      0x093E,
      0x0930,
    ]);
    final transliteration = detector.compareValues(
      field: 'name',
      leftDocument: DocumentType.aadhaar,
      rightDocument: DocumentType.khatauni,
      leftValue: 'Ramesh Kumar',
      rightValue: hindiName,
    );
    expect(abbreviation.category, MatchCategory.possibleVariation);
    expect(transliteration.category, MatchCategory.possibleVariation);
    expect(abbreviation.needsAttention, isTrue);
    expect(transliteration.explanation, contains('verify'));
  });

  test('detects differences across documents without claiming identity', () {
    final item = BeneficiaryCase(
      id: 'case-1',
      beneficiaryName: 'Ramesh Kumar',
      district: 'Demo',
      createdAt: DateTime(2026),
      documents: {
        DocumentType.aadhaar: const DocumentRecord(
          type: DocumentType.aadhaar,
          name: 'Ramesh Kumar',
        ),
        DocumentType.bankPassbook: const DocumentRecord(
          type: DocumentType.bankPassbook,
          name: 'Suresh Patel',
        ),
      },
    );
    final comparisons = detector.compareCase(item);
    expect(comparisons, hasLength(1));
    expect(comparisons.single.category, MatchCategory.discrepancy);
    expect(comparisons.single.explanation, contains('person should review'));
  });

  test('excludes unavailable and not-applicable documents from comparison', () {
    final item = BeneficiaryCase(
      id: 'case-status',
      beneficiaryName: 'Ramesh Kumar',
      district: 'Demo',
      createdAt: DateTime(2026),
      documents: {
        DocumentType.aadhaar: const DocumentRecord(
          type: DocumentType.aadhaar,
          name: 'Ramesh Kumar',
        ),
        DocumentType.bankPassbook: const DocumentRecord(
          type: DocumentType.bankPassbook,
          name: 'Different Name',
          status: DocumentStatus.unavailable,
        ),
        DocumentType.khatauni: const DocumentRecord(
          type: DocumentType.khatauni,
          name: 'Another Name',
          status: DocumentStatus.notApplicable,
        ),
      },
    );
    expect(detector.compareCase(item), isEmpty);
  });
}
