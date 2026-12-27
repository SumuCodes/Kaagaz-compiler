import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/beneficiary_case.dart';

typedef AppDocumentsDirectoryProvider = Future<Directory> Function();

/// Stores document images in the application's private documents directory.
///
/// Image files are deliberately never deleted here. A saved case may still
/// reference a file through another document record, so cleanup needs a
/// repository-wide reference check before it can be considered safe.
class ImageStorageService {
  ImageStorageService({
    AppDocumentsDirectoryProvider? documentsDirectoryProvider,
  }) : _documentsDirectoryProvider =
           documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  final AppDocumentsDirectoryProvider _documentsDirectoryProvider;

  Future<String> storeImage(
    String sourcePath, {
    required String caseId,
    required DocumentType type,
    String? originalName,
  }) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw FileSystemException('Selected image does not exist.', sourcePath);
    }

    final root = await _storageDirectory();
    final extension = _extension(originalName ?? sourcePath);
    final stem = '${_safePart(caseId)}_${type.name}';
    var suffix = DateTime.now().microsecondsSinceEpoch;
    late File destination;
    while (true) {
      destination = File(
        '${root.path}${Platform.pathSeparator}$stem-$suffix$extension',
      );
      try {
        // Exclusive creation prevents a collision from overwriting an image
        // already owned by this app.
        await destination.create(exclusive: true);
      } on FileSystemException catch (error) {
        if (error.osError?.errorCode == 17 || await destination.exists()) {
          suffix++;
          continue;
        }
        rethrow;
      }

      final output = destination.openWrite();
      try {
        await source.openRead().pipe(output);
        return destination.path;
      } on Object {
        try {
          await output.close();
        } on Object {
          // Preserve the original copy error below.
        }
        // A partial file created by this call has not yet been referenced by
        // any case, so removing that partial file is safe.
        try {
          if (await destination.exists()) await destination.delete();
        } on FileSystemException {
          // Keep the original copy error as the useful failure.
        }
        rethrow;
      }
    }
  }

  Future<String> storeImageBytes(
    List<int> bytes, {
    required String caseId,
    required DocumentType type,
    String? originalName,
  }) async {
    final root = await _storageDirectory();
    final extension = _extension(originalName ?? 'attachment.img');
    final stem = '${_safePart(caseId)}_${type.name}';
    var suffix = DateTime.now().microsecondsSinceEpoch;
    while (true) {
      final destination = File(
        '${root.path}${Platform.pathSeparator}$stem-$suffix$extension',
      );
      try {
        await destination.create(exclusive: true);
      } on FileSystemException {
        if (await destination.exists()) {
          suffix++;
          continue;
        }
        rethrow;
      }

      try {
        await destination.writeAsBytes(bytes, flush: true);
        return destination.path;
      } on Object {
        try {
          if (await destination.exists()) await destination.delete();
        } on FileSystemException {
          // The partial file is new and unreferenced; a failed cleanup is safe.
        }
        rethrow;
      }
    }
  }

  Future<bool> isManagedImage(String path) async {
    try {
      final root = await _storageDirectory();
      final absolutePath = File(path).absolute.path;
      final rootPath = Directory(root.path).absolute.path;
      return absolutePath.startsWith('$rootPath${Platform.pathSeparator}');
    } on Object {
      return false;
    }
  }

  Future<bool> imageExists(String path) async {
    try {
      return await File(path).exists();
    } on FileSystemException {
      return false;
    }
  }

  /// Deletes a managed attachment only when no remaining case references it.
  /// Unmanaged legacy paths and shared attachments are retained.
  Future<bool> deleteIfUnreferenced(
    String path,
    List<BeneficiaryCase> remainingCases,
  ) async {
    try {
      if (!await isManagedImage(path)) return true;
      final normalized = File(path).absolute.path;
      final referenced = remainingCases.any(
        (item) => item.documents.values.any(
          (record) =>
              record.imagePath != null &&
              File(record.imagePath!).absolute.path == normalized,
        ),
      );
      if (referenced) return true;
      final file = File(normalized);
      if (await file.exists()) await file.delete();
      return true;
    } on Object {
      return false;
    }
  }

  Future<Directory> _storageDirectory() async {
    final documents = await _documentsDirectoryProvider();
    final directory = Directory(
      '${documents.path}${Platform.pathSeparator}kaagaz_attachments',
    );
    await directory.create(recursive: true);
    return directory;
  }

  String _extension(String path) {
    final fileName = path.split(RegExp(r'[/\\]')).last;
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return '.img';
    final extension = fileName.substring(dot).toLowerCase();
    return RegExp(r'^\.[a-z0-9]{1,10}$').hasMatch(extension)
        ? extension
        : '.img';
  }

  String _safePart(String value) =>
      value.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
}
