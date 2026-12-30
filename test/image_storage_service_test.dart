import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/app/app_controller.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/services/case_repository.dart';
import 'package:kaagaz_compiler/services/image_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDirectory;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('kaagaz-images-');
  });

  tearDown(() async {
    if (await tempDirectory.exists()) {
      await tempDirectory.delete(recursive: true);
    }
  });

  ImageStorageService storage() => ImageStorageService(
    documentsDirectoryProvider: () async => tempDirectory,
  );

  test(
    'copies images into private storage without overwriting prior files',
    () async {
      final source = File(
        '${tempDirectory.path}${Platform.pathSeparator}scan.jpg',
      );
      await source.writeAsBytes([1, 2, 3, 4]);
      final service = storage();

      final first = await service.storeImage(
        source.path,
        caseId: 'case-1',
        type: DocumentType.aadhaar,
        originalName: 'scan.jpg',
      );
      final second = await service.storeImage(
        source.path,
        caseId: 'case-1',
        type: DocumentType.aadhaar,
        originalName: 'scan.jpg',
      );

      expect(first, isNot(source.path));
      expect(second, isNot(first));
      expect(await service.isManagedImage(first), isTrue);
      expect(await service.readAttachmentBytes(first), [1, 2, 3, 4]);
      expect(await service.readAttachmentBytes(second), [1, 2, 3, 4]);
    },
  );

  test('missing source files fail cleanly', () async {
    await expectLater(
      storage().storeImage(
        '${tempDirectory.path}${Platform.pathSeparator}missing.jpg',
        caseId: 'case-1',
        type: DocumentType.aadhaar,
      ),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('storage setup failures are returned to the caller', () async {
    final service = ImageStorageService(
      documentsDirectoryProvider: () async =>
          throw FileSystemException('Documents directory unavailable.'),
    );
    final source = File(
      '${tempDirectory.path}${Platform.pathSeparator}scan.jpg',
    );
    await source.writeAsBytes([9]);

    await expectLater(
      service.storeImage(
        source.path,
        caseId: 'case-1',
        type: DocumentType.aadhaar,
      ),
      throwsA(isA<FileSystemException>()),
    );
  });

  test(
    'clearing one record reference does not delete its image file',
    () async {
      final source = File(
        '${tempDirectory.path}${Platform.pathSeparator}shared.jpg',
      );
      await source.writeAsBytes([3, 2, 1]);
      final path = await storage().storeImage(
        source.path,
        caseId: 'shared-case',
        type: DocumentType.aadhaar,
        originalName: 'shared.jpg',
      );
      final record = DocumentRecord(
        type: DocumentType.aadhaar,
        imagePath: path,
        imageName: 'shared.jpg',
      );

      final removedReference = record.copyWith(removeImage: true);

      expect(removedReference.imagePath, isNull);
      expect(await File(path).exists(), isTrue);
    },
  );

  test(
    'startup migrates an existing attachment and retains the old file',
    () async {
      SharedPreferences.setMockInitialValues({});
      final source = File(
        '${tempDirectory.path}${Platform.pathSeparator}legacy.jpg',
      );
      await source.writeAsBytes([5, 6, 7]);
      final item = BeneficiaryCase(
        id: 'legacy-case',
        beneficiaryName: 'Example',
        district: 'Lucknow',
        createdAt: DateTime(2026),
        documents: {
          DocumentType.aadhaar: DocumentRecord(
            type: DocumentType.aadhaar,
            imagePath: source.path,
            imageName: 'legacy.jpg',
          ),
        },
      );
      final repository = CaseRepository();
      await repository.saveCases([item]);
      final controller = AppController(
        repository: repository,
        imageStorageService: storage(),
      );

      await controller.initialize();

      final migratedPath = controller
          .caseById(item.id)
          .documents[DocumentType.aadhaar]!
          .imagePath;
      expect(migratedPath, isNot(source.path));
      expect(
        await storage().readAttachmentBytes(migratedPath!),
        [5, 6, 7],
      );
      expect(await source.exists(), isTrue);
      final reloaded = await repository.loadCases();
      expect(
        reloaded.single.documents[DocumentType.aadhaar]!.imagePath,
        migratedPath,
      );
      controller.dispose();
    },
  );

  test('failed migration preserves existing saved paths', () async {
    SharedPreferences.setMockInitialValues({});
    final source = File(
      '${tempDirectory.path}${Platform.pathSeparator}legacy.jpg',
    );
    await source.writeAsBytes([8]);
    final item = BeneficiaryCase(
      id: 'legacy-case',
      beneficiaryName: 'Example',
      district: 'Lucknow',
      createdAt: DateTime(2026),
      documents: {
        DocumentType.aadhaar: DocumentRecord(
          type: DocumentType.aadhaar,
          imagePath: source.path,
          imageName: 'legacy.jpg',
        ),
      },
    );
    final repository = CaseRepository();
    await repository.saveCases([item]);
    final controller = AppController(
      repository: repository,
      imageStorageService: ImageStorageService(
        documentsDirectoryProvider: () async =>
            throw FileSystemException('Storage unavailable.'),
      ),
    );

    await controller.initialize();

    expect(
      controller.caseById(item.id).documents[DocumentType.aadhaar]!.imagePath,
      source.path,
    );
    expect(await source.exists(), isTrue);
    final reloaded = await repository.loadCases();
    expect(
      reloaded.single.documents[DocumentType.aadhaar]!.imagePath,
      source.path,
    );
    controller.dispose();
  });
}
