import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/app/app_controller.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/case_backup_service.dart';
import 'package:kaagaz_compiler/services/case_repository.dart';
import 'package:kaagaz_compiler/services/image_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDirectory;
  late ImageStorageService imageStorage;
  late CaseBackupService backupService;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('kaagaz-backup-');
    imageStorage = ImageStorageService(
      documentsDirectoryProvider: () async => tempDirectory,
    );
    backupService = CaseBackupService(imageStorage);
  });

  tearDown(() async {
    if (await tempDirectory.exists()) {
      await tempDirectory.delete(recursive: true);
    }
  });

  test('backup round trip retains case data and attachment bytes', () async {
    final source = File('${tempDirectory.path}${Platform.pathSeparator}id.jpg');
    await source.writeAsBytes([7, 8, 9, 10]);
    final item = BeneficiaryCase(
      id: 'backup-case',
      beneficiaryName: 'Example Person',
      district: 'Lucknow',
      preferredLanguage: 'hi',
      createdAt: DateTime(2026, 5, 4),
      documents: {
        DocumentType.aadhaar: DocumentRecord(
          type: DocumentType.aadhaar,
          name: 'Example Person',
          originalName: 'Example P.',
          imagePath: source.path,
          imageName: 'id.jpg',
          confirmed: true,
        ),
      },
      completedActionIds: {'review_records'},
      mismatchReviews: {
        'name-review': const MismatchReview(
          decision: MismatchDecision.needsVerification,
          note: 'Check original records',
        ),
      },
    );

    final bytes = await backupService.createBackup([item]);
    final archive = ZipDecoder().decodeBytes(bytes, verify: true);
    final manifest = jsonDecode(
      utf8.decode(archive.find('manifest.json')!.readBytes()!),
    ) as Map<String, dynamic>;
    final prepared = backupService.validateBackup(bytes);
    final restored = await backupService.storeAttachments(prepared);
    final restoredDocument = restored.single.documents[DocumentType.aadhaar]!;

    expect(manifest['format'], 'kaagaz_compiler_backup');
    expect(manifest['version'], 1);
    expect(manifest['createdAt'], isA<String>());
    expect(
      prepared.cases.single.completedActionIds,
      contains('review_records'),
    );
    expect(
      prepared.cases.single.mismatchReviews['name-review']?.note,
      'Check original records',
    );
    expect(restoredDocument.name, 'Example Person');
    expect(restoredDocument.originalName, 'Example P.');
    expect(restoredDocument.imagePath, isNot(source.path));
    expect(await File(restoredDocument.imagePath!).readAsBytes(), [
      7,
      8,
      9,
      10,
    ]);
  });

  test('rejects invalid archives before restoring cases', () {
    expect(
      () => backupService.validateBackup([1, 2, 3]),
      throwsA(isA<CaseBackupException>()),
    );
  });

  test('rejects duplicate case IDs inside a backup', () async {
    final item = BeneficiaryCase(
      id: 'duplicate',
      beneficiaryName: 'Example',
      district: 'Lucknow',
      createdAt: DateTime(2026),
    );
    final bytes = await backupService.createBackup([item, item]);

    expect(
      () => backupService.validateBackup(bytes),
      throwsA(
        isA<CaseBackupException>().having(
          (error) => error.messageKey,
          'messageKey',
          'duplicateBackupCaseIds',
        ),
      ),
    );
  });

  test('restore rejects an ID collision and keeps existing cases', () async {
    SharedPreferences.setMockInitialValues({});
    final item = BeneficiaryCase(
      id: 'already-here',
      beneficiaryName: 'Existing Person',
      district: 'Lucknow',
      createdAt: DateTime(2026),
    );
    final repository = CaseRepository();
    await repository.saveCases([item]);
    final controller = AppController(
      repository: repository,
      imageStorageService: imageStorage,
    );
    await controller.initialize();
    final bytes = await controller.createCaseBackup();

    await expectLater(
      controller.restoreCaseBackup(bytes),
      throwsA(
        isA<CaseBackupException>().having(
          (error) => error.messageKey,
          'messageKey',
          'duplicateExistingCaseIds',
        ),
      ),
    );
    expect(controller.cases, hasLength(1));
    expect(controller.cases.single.beneficiaryName, 'Existing Person');
    expect((await repository.loadCases()).single.id, 'already-here');
    controller.dispose();
  });
}
