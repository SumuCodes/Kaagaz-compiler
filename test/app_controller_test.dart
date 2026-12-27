import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/app/app_controller.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/case_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('document changes preserve prior actions as stale history', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = CaseRepository();
    final item = BeneficiaryCase(
      id: 'case-1',
      beneficiaryName: 'Ramesh Kumar',
      district: 'Lucknow',
      createdAt: DateTime(2026),
      documents: {
        DocumentType.aadhaar: DocumentRecord(
          type: DocumentType.aadhaar,
          name: 'Ramesh Kumar',
        ),
      },
      completedActionIds: {'review_records'},
    );
    await repository.saveCases([item]);
    final controller = AppController(repository: repository);
    await controller.initialize();

    await controller.saveDocument(
      item.id,
      item.documents[DocumentType.aadhaar]!.copyWith(name: 'Ramesh K.'),
    );
    expect(controller.caseById(item.id).completedActionIds, {'review_records'});
    expect(controller.caseById(item.id).actionPlanStale, isTrue);
    expect(controller.caseById(item.id).analysisStale, isTrue);

    await controller.saveCase(
      controller
          .caseById(item.id)
          .copyWith(completedActionIds: {'review_records'}),
    );
    await controller.saveDocument(
      item.id,
      controller
          .caseById(item.id)
          .documents[DocumentType.aadhaar]!
          .copyWith(imageName: 'new-preview.jpg'),
    );
    expect(
      controller.caseById(item.id).completedActionIds,
      contains('review_records'),
    );
    controller.dispose();
  });
}
