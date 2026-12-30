import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../models/beneficiary_case.dart';
import '../models/case_journey.dart';
import 'image_storage_service.dart';
import 'secure_payload_codec.dart';

class CaseBackupException implements Exception {
  const CaseBackupException(this.messageKey);

  final String messageKey;

  @override
  String toString() => messageKey;
}

class PreparedCaseBackup {
  const PreparedCaseBackup({required this.cases, required this.attachments});

  final List<BeneficiaryCase> cases;
  final Map<String, List<int>> attachments;
}

/// Reads and writes versioned Kaagaz Compiler ZIP backups.
class CaseBackupService {
  CaseBackupService(this._imageStorage, {this._codec});

  static const _format = 'kaagaz_compiler_backup';
  static const _version = 1;
  static const _manifestName = 'manifest.json';
  static const _casesName = 'cases.json';
  static const _maxArchiveBytes = 256 * 1024 * 1024;
  static const _maxExpandedBytes = 512 * 1024 * 1024;
  static const _maxEntryBytes = 64 * 1024 * 1024;
  static const _maxEntries = 10000;

  final ImageStorageService _imageStorage;
  final SecurePayloadCodec? _codec;

  Future<Uint8List> createBackup(List<BeneficiaryCase> cases) async {
    final plain = await _createPlainBackup(cases);
    if (_codec == null) return plain;
    final encrypted = await _codec.encrypt(base64Encode(plain));
    final result = Uint8List.fromList(utf8.encode(encrypted));
    if (result.length > _maxArchiveBytes) {
      throw const CaseBackupException('backupTooLarge');
    }
    return result;
  }

  Future<Uint8List> _createPlainBackup(List<BeneficiaryCase> cases) async {
    try {
      final archive = Archive();
      final attachmentNamesByPath = <String, String>{};
      final attachmentBytes = <String, List<int>>{};
      final caseData = <Map<String, Object?>>[];

      for (var caseIndex = 0; caseIndex < cases.length; caseIndex++) {
        final item = cases[caseIndex];
        final caseJson = item.toJson();
        final documents = Map<String, dynamic>.from(
          caseJson['documents']! as Map,
        );
        Future<String?> archiveAttachment(
          String? path,
          String? originalName,
        ) async {
          if (path == null || path.isEmpty) return path;
          if (!await _imageStorage.imageExists(path)) {
            throw const CaseBackupException('backupImageMissing');
          }
          final key = File(path).absolute.path;
          var archiveName = attachmentNamesByPath[key];
          if (archiveName == null) {
            archiveName = _attachmentArchiveName(
              attachmentBytes.length + 1,
              originalName ?? path,
            );
            final fileBytes = await _imageStorage.readAttachmentBytes(path);
            if (fileBytes.length > _maxEntryBytes) {
              throw const CaseBackupException('backupTooLarge');
            }
            attachmentNamesByPath[key] = archiveName;
            attachmentBytes[archiveName] = fileBytes;
          }
          return archiveName;
        }

        for (final entry in item.documents.entries) {
          final documentJson = Map<String, dynamic>.from(
            documents[entry.key.name] as Map,
          );
          documents[entry.key.name] = {
            ...documentJson,
            'imagePath': await archiveAttachment(
              entry.value.imagePath,
              entry.value.imageName,
            ),
          };
        }

        final journey = Map<String, dynamic>.from(caseJson['journey']! as Map);
        final rawCorrections = journey['correctedDocuments'] as List<dynamic>;
        journey['correctedDocuments'] = [
          for (final rawCorrection in rawCorrections)
            await _archiveCorrection(
              Map<String, dynamic>.from(rawCorrection as Map),
              archiveAttachment,
            ),
        ];
        final rawJourneyAttachments = journey['attachments'] as List<dynamic>;
        journey['attachments'] = [
          for (final rawAttachment in rawJourneyAttachments)
            await _archiveJourneyAttachment(
              Map<String, dynamic>.from(rawAttachment as Map),
              archiveAttachment,
            ),
        ];
        caseData.add({...caseJson, 'documents': documents, 'journey': journey});
      }

      final createdAt = DateTime.now().toUtc();
      archive
        ..addFile(
          ArchiveFile.string(
            _manifestName,
            jsonEncode({
              'format': _format,
              'version': _version,
              'createdAt': createdAt.toIso8601String(),
              'caseCount': cases.length,
              'casesFile': _casesName,
            }),
          ),
        )
        ..addFile(
          ArchiveFile.string(_casesName, jsonEncode({'cases': caseData})),
        );
      for (final entry in attachmentBytes.entries) {
        archive.addFile(ArchiveFile.bytes(entry.key, entry.value));
      }

      final bytes = Uint8List.fromList(ZipEncoder().encodeBytes(archive));
      if (bytes.length > _maxArchiveBytes) {
        throw const CaseBackupException('backupTooLarge');
      }
      return bytes;
    } on CaseBackupException {
      rethrow;
    } on Object {
      throw const CaseBackupException('backupFailed');
    }
  }

  PreparedCaseBackup validateBackup(List<int> bytes) {
    if (bytes.isEmpty || bytes.length > _maxArchiveBytes) {
      throw const CaseBackupException('invalidBackup');
    }
    try {
      final archive = ZipDecoder().decodeBytes(bytes, verify: true);
      if (archive.length < 2 || archive.length > _maxEntries) {
        throw const CaseBackupException('invalidBackup');
      }
      final files = <String, ArchiveFile>{};
      var expandedBytes = 0;
      for (final file in archive) {
        if (!file.isFile || files.containsKey(file.name)) {
          throw const CaseBackupException('invalidBackup');
        }
        if (!_isSafeEntryName(file.name)) {
          throw const CaseBackupException('invalidBackup');
        }
        if (file.size > _maxEntryBytes) {
          throw const CaseBackupException('backupTooLarge');
        }
        expandedBytes += file.size;
        if (expandedBytes > _maxExpandedBytes) {
          throw const CaseBackupException('backupTooLarge');
        }
        files[file.name] = file;
      }

      final manifestFile = files[_manifestName];
      final casesFile = files[_casesName];
      if (manifestFile == null || casesFile == null) {
        throw const CaseBackupException('invalidBackup');
      }
      final manifest = _decodeJsonMap(_readArchiveFile(manifestFile));
      if (manifest['format'] != _format ||
          manifest['version'] != _version ||
          manifest['casesFile'] != _casesName ||
          manifest['caseCount'] is! int) {
        throw const CaseBackupException('invalidBackup');
      }
      DateTime.parse(manifest['createdAt'] as String);

      final casesJson = _decodeJsonMap(_readArchiveFile(casesFile));
      final rawCases = casesJson['cases'];
      if (rawCases is! List || rawCases.length != manifest['caseCount']) {
        throw const CaseBackupException('invalidBackup');
      }
      final parsedCases = <BeneficiaryCase>[];
      final caseIds = <String>{};
      final referencedAttachments = <String>{};
      final attachments = <String, List<int>>{};
      for (final rawCase in rawCases) {
        if (rawCase is! Map) {
          throw const CaseBackupException('invalidBackup');
        }
        final item = BeneficiaryCase.fromJson(
          Map<String, dynamic>.from(rawCase),
        );
        if (!caseIds.add(item.id)) {
          throw const CaseBackupException('duplicateBackupCaseIds');
        }
        for (final record in item.documents.values) {
          _collectAttachment(
            record.imagePath,
            files,
            referencedAttachments,
            attachments,
          );
        }
        for (final correction in item.journey.correctedDocuments) {
          _collectAttachment(
            correction.previousVersion.imagePath,
            files,
            referencedAttachments,
            attachments,
          );
        }
        for (final attachment in item.journey.attachments) {
          _collectAttachment(
            attachment.path,
            files,
            referencedAttachments,
            attachments,
          );
        }
        parsedCases.add(item);
      }
      final expectedEntries = <String>{_manifestName, _casesName}
        ..addAll(referencedAttachments);
      if (files.keys.toSet().difference(expectedEntries).isNotEmpty ||
          expectedEntries.difference(files.keys.toSet()).isNotEmpty) {
        throw const CaseBackupException('invalidBackup');
      }
      return PreparedCaseBackup(cases: parsedCases, attachments: attachments);
    } on CaseBackupException {
      rethrow;
    } on Object {
      throw const CaseBackupException('invalidBackup');
    }
  }

  Future<PreparedCaseBackup> validateBackupAsync(List<int> bytes) async {
    if (_codec == null) return validateBackup(bytes);
    try {
      final encoded = utf8.decode(bytes);
      if (!encoded.startsWith('enc:v1:')) return validateBackup(bytes);
      final clear = await _codec.decrypt(encoded);
      return validateBackup(base64Decode(clear));
    } on CaseBackupException {
      rethrow;
    } on Object {
      throw const CaseBackupException('invalidBackup');
    }
  }

  Future<List<BeneficiaryCase>> storeAttachments(
    PreparedCaseBackup backup,
  ) async {
    final managedPaths = <String, String>{};
    final restoredCases = <BeneficiaryCase>[];
    for (final item in backup.cases) {
      final documents = Map<DocumentType, DocumentRecord>.from(item.documents);
      for (final entry in item.documents.entries) {
        final archivePath = entry.value.imagePath;
        if (archivePath == null) continue;
        var managedPath = managedPaths[archivePath];
        if (managedPath == null) {
          final bytes = backup.attachments[archivePath];
          if (bytes == null) {
            throw const CaseBackupException('invalidBackup');
          }
          managedPath = await _imageStorage.storeImageBytes(
            bytes,
            caseId: item.id,
            type: entry.key,
            originalName: entry.value.imageName ?? archivePath,
          );
          if (!await _imageStorage.imageExists(managedPath)) {
            throw const CaseBackupException('restoreFailed');
          }
          managedPaths[archivePath] = managedPath;
        }
        documents[entry.key] = entry.value.copyWith(imagePath: managedPath);
      }
      final corrections = <CorrectedDocumentRecord>[];
      for (final correction in item.journey.correctedDocuments) {
        final previousPath = correction.previousVersion.imagePath;
        final restoredPath = previousPath == null
            ? null
            : await _storeArchiveAttachment(
                previousPath,
                backup,
                managedPaths,
                caseId: item.id,
                type: correction.type,
              );
        corrections.add(
          CorrectedDocumentRecord(
            id: correction.id,
            type: correction.type,
            previousVersion: correction.previousVersion.copyWith(
              imagePath: restoredPath,
            ),
            correctionDate: correction.correctionDate,
            authority: correction.authority,
            status: correction.status,
            createdAt: correction.createdAt,
            acknowledgement: correction.acknowledgement,
            notes: correction.notes,
          ),
        );
      }
      final journeyAttachments = <JourneyAttachment>[];
      for (final attachment in item.journey.attachments) {
        final restoredPath = await _storeJourneyAttachment(
          attachment,
          backup,
          managedPaths,
          item.id,
        );
        journeyAttachments.add(
          JourneyAttachment(
            id: attachment.id,
            name: attachment.name,
            path: restoredPath,
            category: attachment.category,
            createdAt: attachment.createdAt,
          ),
        );
      }
      restoredCases.add(
        item.copyWith(
          documents: documents,
          journey: item.journey.copyWith(
            correctedDocuments: corrections,
            attachments: journeyAttachments,
          ),
        ),
      );
    }

    return restoredCases;
  }

  void _collectAttachment(
    String? imagePath,
    Map<String, ArchiveFile> files,
    Set<String> referencedAttachments,
    Map<String, List<int>> attachments,
  ) {
    if (imagePath == null) return;
    if (!_isSafeAttachmentReference(imagePath)) {
      throw const CaseBackupException('invalidBackup');
    }
    final file = files[imagePath];
    if (file == null) throw const CaseBackupException('invalidBackup');
    referencedAttachments.add(imagePath);
    attachments.putIfAbsent(imagePath, () => _readArchiveFile(file));
  }

  Future<Map<String, Object?>> _archiveCorrection(
    Map<String, dynamic> correction,
    Future<String?> Function(String?, String?) archiveAttachment,
  ) async {
    final previous = Map<String, dynamic>.from(
      correction['previousVersion'] as Map,
    );
    return {
      ...correction,
      'previousVersion': {
        ...previous,
        'imagePath': await archiveAttachment(
          previous['imagePath'] as String?,
          previous['imageName'] as String?,
        ),
      },
    };
  }

  Future<Map<String, Object?>> _archiveJourneyAttachment(
    Map<String, dynamic> attachment,
    Future<String?> Function(String?, String?) archiveAttachment,
  ) async => {
    ...attachment,
    'path': await archiveAttachment(
      attachment['path'] as String?,
      attachment['name'] as String?,
    ),
  };

  Future<String> _storeArchiveAttachment(
    String archivePath,
    PreparedCaseBackup backup,
    Map<String, String> managedPaths, {
    required String caseId,
    required DocumentType type,
  }) async {
    var managedPath = managedPaths[archivePath];
    if (managedPath != null) return managedPath;
    final bytes = backup.attachments[archivePath];
    if (bytes == null) throw const CaseBackupException('invalidBackup');
    managedPath = await _imageStorage.storeImageBytes(
      bytes,
      caseId: caseId,
      type: type,
      originalName: archivePath,
    );
    if (!await _imageStorage.imageExists(managedPath)) {
      throw const CaseBackupException('restoreFailed');
    }
    managedPaths[archivePath] = managedPath;
    return managedPath;
  }

  Future<String> _storeJourneyAttachment(
    JourneyAttachment attachment,
    PreparedCaseBackup backup,
    Map<String, String> managedPaths,
    String caseId,
  ) async {
    var managedPath = managedPaths[attachment.path];
    if (managedPath != null) return managedPath;
    final bytes = backup.attachments[attachment.path];
    if (bytes == null) throw const CaseBackupException('invalidBackup');
    managedPath = await _imageStorage.storeCaseAttachmentBytes(
      bytes,
      caseId: caseId,
      category: attachment.category,
      originalName: attachment.name,
    );
    if (!await _imageStorage.imageExists(managedPath)) {
      throw const CaseBackupException('restoreFailed');
    }
    managedPaths[attachment.path] = managedPath;
    return managedPath;
  }

  Map<String, dynamic> _decodeJsonMap(List<int> bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) throw const FormatException('Expected a JSON object.');
    return Map<String, dynamic>.from(decoded);
  }

  List<int> _readArchiveFile(ArchiveFile file) {
    final bytes = file.readBytes();
    if (bytes == null) throw const FormatException('Missing archive data.');
    return bytes;
  }

  bool _isSafeEntryName(String name) =>
      name == _manifestName ||
      name == _casesName ||
      _isSafeAttachmentReference(name);

  bool _isSafeAttachmentReference(String name) {
    if (!name.startsWith('attachments/')) return false;
    final leaf = name.substring('attachments/'.length);
    return leaf.isNotEmpty &&
        !leaf.contains('/') &&
        !leaf.contains('\\') &&
        leaf != '.' &&
        leaf != '..';
  }

  String _attachmentArchiveName(int index, String originalName) {
    final leaf = originalName.split(RegExp(r'[/\\]')).last;
    final dot = leaf.lastIndexOf('.');
    final rawExtension = dot < 0 ? '' : leaf.substring(dot).toLowerCase();
    final extension = RegExp(r'^\.[a-z0-9]{1,10}$').hasMatch(rawExtension)
        ? rawExtension
        : '.img';
    return 'attachments/image_${index.toString().padLeft(6, '0')}$extension';
  }
}
