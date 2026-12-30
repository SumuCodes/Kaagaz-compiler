import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/app/app_controller.dart';
import 'package:kaagaz_compiler/models/beneficiary_case.dart';
import 'package:kaagaz_compiler/models/case_journey.dart';
import 'package:kaagaz_compiler/services/case_repository.dart';
import 'package:kaagaz_compiler/services/image_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDirectory;
  late CaseRepository repository;
  late ImageStorageService imageStorage;
  late AppController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDirectory = await Directory.systemTemp.createTemp('kaagaz-journey-');
    repository = CaseRepository();
    imageStorage = ImageStorageService(
      documentsDirectoryProvider: () async => tempDirectory,
    );
    await repository.saveCases([
      BeneficiaryCase(
        id: 'journey-case',
        beneficiaryName: 'Synthetic Applicant',
        district: 'Example District',
        createdAt: DateTime(2026, 12, 30),
      ),
    ]);
    controller = AppController(
      repository: repository,
      imageStorageService: imageStorage,
    );
    await controller.initialize();
  });

  tearDown(() async {
    controller.dispose();
    if (await tempDirectory.exists()) {
      await tempDirectory.delete(recursive: true);
    }
  });

  test(
    'pending portal handoff is persisted for return after app restart',
    () async {
      final handoff = await controller.beginExternalPortalHandoff(
        'journey-case',
        serviceName: 'UIDAI',
        host: 'myaadhaar.uidai.gov.in',
      );
      final restartedController = AppController(
        repository: repository,
        imageStorageService: imageStorage,
      );
      await restartedController.initialize();

      expect(
        restartedController
            .caseById('journey-case')
            .journey
            .pendingPortalHandoff
            ?.id,
        handoff.id,
      );
      await restartedController.completeExternalPortalHandoff(
        'journey-case',
        handoff.id,
        notes: 'Synthetic visit note; no status retrieved.',
      );
      expect(
        restartedController.caseById('journey-case').journey.events.single.type,
        JourneyEventType.externalServiceVisited,
      );
      expect(
        restartedController
            .caseById('journey-case')
            .journey
            .pendingPortalHandoff,
        isNull,
      );
      restartedController.dispose();
    },
  );

  test(
    'removing evidence detaches its progress references and deletes file',
    () async {
      final source = File(
        '${tempDirectory.path}${Platform.pathSeparator}receipt.png',
      );
      await source.writeAsBytes([137, 80, 78, 71]);
      final attachment = await controller.addJourneyAttachment(
        'journey-case',
        source.path,
        category: 'application_evidence',
        originalName: 'receipt.png',
      );
      await controller.recordJourneyEvent(
        'journey-case',
        type: JourneyEventType.acknowledgementReceived,
        attachmentIds: [attachment.id],
      );

      final removed = await controller.removeJourneyAttachment(
        'journey-case',
        attachment.id,
      );
      final item = controller.caseById('journey-case');

      expect(removed, isTrue);
      expect(item.journey.attachments, isEmpty);
      expect(item.journey.events.single.attachmentIds, isEmpty);
      expect(await File(attachment.path).exists(), isFalse);
    },
  );
}
