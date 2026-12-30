import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/app/app_controller.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/models/case_journey.dart';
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
    expect(
      await imageStorage.readAttachmentBytes(restoredDocument.imagePath!),
      [7, 8, 9, 10],
    );
  });

  test(
    'backup round trip retains journey and corrected-document attachments',
    () async {
      final previous = File(
        '${tempDirectory.path}${Platform.pathSeparator}previous.pdf',
      );
      final evidence = File(
        '${tempDirectory.path}${Platform.pathSeparator}receipt.pdf',
      );
      await previous.writeAsBytes([1, 2, 3]);
      await evidence.writeAsBytes([4, 5, 6]);
      final item = BeneficiaryCase(
        id: 'journey-backup-case',
        beneficiaryName: 'Synthetic Applicant',
        district: 'Example District',
        createdAt: DateTime(2026, 1, 1),
        journey: CaseJourney(
          events: [
            JourneyEvent(
              id: 'event-1',
              type: JourneyEventType.acknowledgementReceived,
              createdAt: DateTime(2026, 1, 2),
              attachmentIds: ['evidence-1'],
            ),
          ],
          attachments: [
            JourneyAttachment(
              id: 'evidence-1',
              name: 'receipt.pdf',
              path: evidence.path,
              category: 'application_evidence',
              createdAt: DateTime(2026, 1, 2),
            ),
          ],
          correctedDocuments: [
            CorrectedDocumentRecord(
              id: 'correction-1',
              type: DocumentType.aadhaar,
              previousVersion: DocumentRecord(
                type: DocumentType.aadhaar,
                name: 'Previous synthetic name',
                imagePath: previous.path,
                imageName: 'previous.pdf',
              ),
              correctionDate: DateTime(2026, 1, 2),
              authority: 'Synthetic authority',
              status: CorrectionVerificationStatus.awaitingExternalVerification,
              createdAt: DateTime(2026, 1, 2),
            ),
          ],
        ),
      );

      final backup = await backupService.createBackup([item]);
      final prepared = backupService.validateBackup(backup);
      final restored = (await backupService.storeAttachments(prepared)).single;
      final restoredCorrection = restored.journey.correctedDocuments.single;
      final restoredEvidence = restored.journey.attachments.single;

      expect(restored.journey.events.single.attachmentIds, ['evidence-1']);
      expect(
        await imageStorage.readAttachmentBytes(
          restoredCorrection.previousVersion.imagePath!,
        ),
        [1, 2, 3],
      );
      expect(await imageStorage.readAttachmentBytes(restoredEvidence.path), [
        4,
        5,
        6,
      ]);
    },
  );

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
