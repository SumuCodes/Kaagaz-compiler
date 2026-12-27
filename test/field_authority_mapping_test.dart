import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/field_authority_mapping.dart';

void main() {
  const mapping = FieldAuthorityMapping();

  test('identity fields use Aadhaar/UIDAI as a reference, not a verdict', () {
    expect(mapping.domainFor('name'), AuthorityDomain.identity);
    expect(mapping.domainFor('fatherName'), AuthorityDomain.identity);
    final assessment = mapping.assess('name', [
      DocumentType.aadhaar,
      DocumentType.bankPassbook,
    ]);
    expect(assessment.supportedInApp, isTrue);
    expect(assessment.references, contains(AuthorityReference.aadhaarUidai));
    expect(assessment.references, contains(AuthorityReference.bankRecords));
    expect(assessment.requiresManualVerification, isTrue);
  });

  test('land-name comparisons keep Aadhaar and revenue records distinct', () {
    final assessment = mapping.assess('name', [DocumentType.khatauni]);
    expect(assessment.references, contains(AuthorityReference.aadhaarUidai));
    expect(assessment.references, contains(AuthorityReference.stateRevenue));
    expect(assessment.requiresManualVerification, isTrue);
  });

  test('payment field mapping identifies bank and PFMS references', () {
    expect(mapping.domainFor('accountNumber'), AuthorityDomain.payment);
    expect(mapping.domainFor('ifsc'), AuthorityDomain.payment);
    final assessment = mapping.assess('accountNumber', const []);
    expect(assessment.supportedInApp, isFalse);
    expect(assessment.requiresManualVerification, isTrue);
    expect(assessment.references, contains(AuthorityReference.bankRecords));
    expect(assessment.references, contains(AuthorityReference.pfms));
  });

  test('land field mapping identifies state revenue references', () {
    expect(mapping.domainFor('khasraNumber'), AuthorityDomain.landRecords);
    final assessment = mapping.assess('khasraNumber', const []);
    expect(assessment.supportedInApp, isFalse);
    expect(assessment.references, [AuthorityReference.stateRevenue]);
  });

  test('address references follow the compared document types', () {
    final assessment = mapping.assess('address', [
      DocumentType.bankPassbook,
      DocumentType.khatauni,
    ]);
    expect(assessment.domain, AuthorityDomain.documentContext);
    expect(assessment.references, contains(AuthorityReference.bankRecords));
    expect(assessment.references, contains(AuthorityReference.stateRevenue));
    expect(
      assessment.references,
      isNot(contains(AuthorityReference.aadhaarUidai)),
    );
  });

  test('unknown fields fall back to manual verification', () {
    final assessment = mapping.assess('unmappedField', const []);
    expect(assessment.domain, AuthorityDomain.manual);
    expect(assessment.supportedInApp, isFalse);
    expect(assessment.requiresManualVerification, isTrue);
    expect(assessment.references, isEmpty);
  });
}
