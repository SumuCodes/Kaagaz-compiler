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

/// Returns only checklists whose requirements are mapped to app document types.
/// Unknown schemes deliberately have no checklist; their documents must not be
/// guessed from the scheme name.
class DocumentChecklistService {
  const DocumentChecklistService();

  List<DocumentChecklistItem> forCase(BeneficiaryCase item) {
    final scheme = (item.schemeId ?? item.scheme).toLowerCase();
    if (scheme == 'pm-kisan' || scheme == 'pmkisan') {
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
    return const [];
  }
}
