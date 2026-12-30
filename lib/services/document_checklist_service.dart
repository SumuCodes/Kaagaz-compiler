import '../models/beneficiary_case.dart';

class DocumentChecklistItem {
  const DocumentChecklistItem({
    required this.id,
    required this.type,
    required this.labelEn,
    required this.required,
  });

  final String id;
  final DocumentType type;
  final String labelEn;
  final bool required;
}

/// Keeps the preparation checklist scheme-driven. The catalog can be replaced
/// by verified directory data without changing the screens.
class DocumentChecklistService {
  const DocumentChecklistService();

  List<DocumentChecklistItem> forCase(BeneficiaryCase item) {
    final scheme = (item.schemeId ?? item.scheme).toLowerCase();
    if (scheme.contains('pm-kisan') || scheme.contains('pmkisan')) {
      return const [
        DocumentChecklistItem(
          id: 'aadhaar',
          type: DocumentType.aadhaar,
          labelEn: 'Aadhaar or identity proof',
          required: true,
        ),
        DocumentChecklistItem(
          id: 'bank-passbook',
          type: DocumentType.bankPassbook,
          labelEn: 'Bank passbook',
          required: true,
        ),
        DocumentChecklistItem(
          id: 'land-record',
          type: DocumentType.khatauni,
          labelEn: 'Land record',
          required: true,
        ),
      ];
    }
    if (scheme.contains('mudra') ||
        scheme.contains('loan') ||
        scheme.contains('education')) {
      return const [
        DocumentChecklistItem(
          id: 'aadhaar',
          type: DocumentType.aadhaar,
          labelEn: 'Aadhaar or identity proof',
          required: true,
        ),
        DocumentChecklistItem(
          id: 'bank-passbook',
          type: DocumentType.bankPassbook,
          labelEn: 'Bank account proof',
          required: true,
        ),
      ];
    }
    return const [
      DocumentChecklistItem(
        id: 'aadhaar',
        type: DocumentType.aadhaar,
        labelEn: 'Aadhaar or identity proof',
        required: true,
      ),
    ];
  }
}
