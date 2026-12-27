import '../models/beneficiary_case.dart';

enum AuthorityDomain { identity, payment, landRecords, documentContext, manual }

enum AuthorityReference { aadhaarUidai, bankRecords, pfms, stateRevenue }

class FieldAuthorityAssessment {
  const FieldAuthorityAssessment({
    required this.field,
    required this.domain,
    required this.supportedInApp,
    required this.references,
  });

  final String field;
  final AuthorityDomain domain;
  final bool supportedInApp;
  final List<AuthorityReference> references;

  bool get requiresManualVerification => true;
}

/// Reference-only mapping. It does not identify which source record is correct
/// or recommend changing every other record to match one source.
class FieldAuthorityMapping {
  const FieldAuthorityMapping();

  static const Map<String, AuthorityDomain> _domains = {
    'name': AuthorityDomain.identity,
    'fatherName': AuthorityDomain.identity,
    'address': AuthorityDomain.documentContext,
    'accountNumber': AuthorityDomain.payment,
    'bankAccountNumber': AuthorityDomain.payment,
    'ifsc': AuthorityDomain.payment,
    'surveyNumber': AuthorityDomain.landRecords,
    'khasraNumber': AuthorityDomain.landRecords,
    'landRecordId': AuthorityDomain.landRecords,
  };

  static const Set<String> _supportedAppFields = {
    'name',
    'fatherName',
    'address',
  };

  AuthorityDomain domainFor(String field) =>
      _domains[field] ?? AuthorityDomain.manual;

  bool supportsField(String field) => _supportedAppFields.contains(field);

  FieldAuthorityAssessment assess(
    String field,
    Iterable<DocumentType> comparedDocuments,
  ) {
    final domain = domainFor(field);
    final documents = comparedDocuments.toSet();
    final references = <AuthorityReference>{};
    switch (domain) {
      case AuthorityDomain.identity:
        references.add(AuthorityReference.aadhaarUidai);
        if (documents.contains(DocumentType.bankPassbook)) {
          references.add(AuthorityReference.bankRecords);
        }
        if (documents.contains(DocumentType.khatauni)) {
          references.add(AuthorityReference.stateRevenue);
        }
      case AuthorityDomain.payment:
        references
          ..add(AuthorityReference.bankRecords)
          ..add(AuthorityReference.pfms);
      case AuthorityDomain.landRecords:
        references.add(AuthorityReference.stateRevenue);
      case AuthorityDomain.documentContext:
        if (documents.contains(DocumentType.aadhaar)) {
          references.add(AuthorityReference.aadhaarUidai);
        }
        if (documents.contains(DocumentType.bankPassbook)) {
          references.add(AuthorityReference.bankRecords);
        }
        if (documents.contains(DocumentType.khatauni)) {
          references.add(AuthorityReference.stateRevenue);
        }
      case AuthorityDomain.manual:
        break;
    }
    return FieldAuthorityAssessment(
      field: field,
      domain: domain,
      supportedInApp: supportsField(field),
      references: references.toList(growable: false),
    );
  }
}
