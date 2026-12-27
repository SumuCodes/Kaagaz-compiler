import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/app/app_controller.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/case_repository.dart';
import 'package:kaagaz_compiler/services/image_storage_service.dart';
import 'package:kaagaz_compiler/services/sensitive_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestRepository extends CaseRepository {
  bool fail = false;
  @override
  Future<bool> saveCases(List<BeneficiaryCase> cases) async =>
      fail ? false : super.saveCases(cases);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    temp = await Directory.systemTemp.createTemp('kaagaz-safety-');
  });

  tearDown(() async {
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  BeneficiaryCase sample(
    String id, {
    Map<DocumentType, DocumentRecord> docs = const {},
  }) => BeneficiaryCase(
    id: id,
    beneficiaryName: '  Person  ',
    district: ' Lucknow ',
    createdAt: DateTime(2025),
    documents: docs,
  );

  test('case edits preserve documents, decisions and action history', () async {
    final item =
        sample(
          'a',
          docs: {
            DocumentType.aadhaar: const DocumentRecord(
              type: DocumentType.aadhaar,
              name: 'Person',
              confirmed: true,
              imagePath: '/old/image.jpg',
            ),
          },
        ).copyWith(
          mismatchReviews: const {
            'name': MismatchReview(decision: MismatchDecision.dismiss),
          },
          completedActionIds: {'review_records'},
        );
    final repo = CaseRepository();
    await repo.saveCases([item]);
    final controller = AppController(repository: repo);
    await controller.initialize();
    await controller.saveCase(
      controller.caseById('a').copyWith(beneficiaryName: ' New Person '),
    );
    final edited = controller.caseById('a');
    expect(edited.beneficiaryName, 'New Person');
    expect(edited.documents[DocumentType.aadhaar]!.imagePath, '/old/image.jpg');
    expect(edited.mismatchReviews['name']!.decision, MismatchDecision.dismiss);
    expect(edited.mismatchReviews['name']!.isStale, isTrue);
    expect(edited.completedActionIds, {'review_records'});
    expect(edited.actionPlanStale, isTrue);
    expect(edited.updatedAt, isNotNull);
    controller.dispose();
  });

  test('required case and available document fields are validated', () async {
    final repo = CaseRepository();
    await repo.saveCases([sample('a')]);
    final controller = AppController(repository: repo);
    await controller.initialize();
    await expectLater(
      controller.saveCase(
        controller.caseById('a').copyWith(beneficiaryName: '  '),
      ),
      throwsStateError,
    );
    await expectLater(
      controller.saveDocument(
        'a',
        const DocumentRecord(type: DocumentType.aadhaar),
      ),
      throwsStateError,
    );
    controller.dispose();
  });

  test(
    'failed case persistence leaves in-memory and stored data intact',
    () async {
      final repo = _TestRepository();
      await repo.saveCases([sample('a')]);
      final controller = AppController(repository: repo);
      await controller.initialize();
      final before = List<BeneficiaryCase>.from(controller.cases);
      repo.fail = true;
      await expectLater(controller.saveCase(sample('new')), throwsStateError);
      expect(controller.cases, before);
      controller.dispose();
    },
  );

  test('case deletion removes only unreferenced managed attachments', () async {
    final source = File('${temp.path}${Platform.pathSeparator}source.jpg');
    await source.writeAsBytes([1, 2, 3]);
    final images = ImageStorageService(
      documentsDirectoryProvider: () async => temp,
    );
    final sharedPath = await images.storeImage(
      source.path,
      caseId: 'a',
      type: DocumentType.aadhaar,
    );
    final uniquePath = await images.storeImage(
      source.path,
      caseId: 'a',
      type: DocumentType.bankPassbook,
    );
    final a = sample(
      'a',
      docs: {
        DocumentType.aadhaar: DocumentRecord(
          type: DocumentType.aadhaar,
          imagePath: sharedPath,
        ),
        DocumentType.bankPassbook: DocumentRecord(
          type: DocumentType.bankPassbook,
          imagePath: uniquePath,
        ),
      },
    );
    final b = sample(
      'b',
      docs: {
        DocumentType.khatauni: DocumentRecord(
          type: DocumentType.khatauni,
          imagePath: sharedPath,
        ),
      },
    );
    final repo = CaseRepository();
    await repo.saveCases([a, b]);
    final controller = AppController(
      repository: repo,
      imageStorageService: images,
    );
    await controller.initialize();
    expect(await controller.deleteCase('a'), isTrue);
    expect(controller.cases.map((caseItem) => caseItem.id), ['b']);
    expect(await File(sharedPath).exists(), isTrue);
    expect(await File(uniquePath).exists(), isFalse);
    controller.dispose();
  });

  test('failed deletion persistence keeps case and attachment', () async {
    final source = File('${temp.path}${Platform.pathSeparator}source.jpg');
    await source.writeAsBytes([1]);
    final images = ImageStorageService(
      documentsDirectoryProvider: () async => temp,
    );
    final path = await images.storeImage(
      source.path,
      caseId: 'a',
      type: DocumentType.aadhaar,
    );
    final item = sample(
      'a',
      docs: {
        DocumentType.aadhaar: DocumentRecord(
          type: DocumentType.aadhaar,
          imagePath: path,
        ),
      },
    );
    final repo = _TestRepository();
    await repo.saveCases([item]);
    final controller = AppController(
      repository: repo,
      imageStorageService: images,
    );
    await controller.initialize();
    repo.fail = true;
    await expectLater(controller.deleteCase('a'), throwsStateError);
    expect(controller.cases.map((caseItem) => caseItem.id), ['a']);
    expect(await File(path).exists(), isTrue);
    controller.dispose();
  });

  test('sensitive numeric identifiers retain only their final four digits', () {
    expect(
      maskSensitiveNumbers('Aadhaar 1234 5678 9012'),
      'Aadhaar ••••••••9012',
    );
    expect(
      maskSensitiveNumbers('account 1234567890123456'),
      'account ••••••••••••3456',
    );
  });

  test('document status distinguishes missing, review and final states', () {
    expect(
      const DocumentRecord(type: DocumentType.aadhaar).reviewState,
      DocumentReviewState.needsReview,
    );
    expect(
      const DocumentRecord(
        type: DocumentType.aadhaar,
        name: 'A',
        confirmed: true,
      ).reviewState,
      DocumentReviewState.reviewed,
    );
    expect(
      const DocumentRecord(
        type: DocumentType.aadhaar,
        status: DocumentStatus.unavailable,
      ).reviewState,
      DocumentReviewState.unavailable,
    );
    expect(
      const DocumentRecord(
        type: DocumentType.aadhaar,
        status: DocumentStatus.notApplicable,
      ).reviewState,
      DocumentReviewState.notApplicable,
    );
  });
}
