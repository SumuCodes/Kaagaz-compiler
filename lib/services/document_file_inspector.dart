import 'dart:io';

enum DocumentFileStatus { readable, unsupported, corrupt, passwordProtected }

class DocumentFileInspection {
  const DocumentFileInspection({required this.status, required this.extension});

  final DocumentFileStatus status;
  final String extension;
  bool get canProcess => status == DocumentFileStatus.readable;
}

/// Performs cheap offline validation before a file is copied into private storage.
/// It deliberately does not claim to extract text or verify document authenticity.
class DocumentFileInspector {
  const DocumentFileInspector();

  static const maxBytes = 64 * 1024 * 1024;

  Future<DocumentFileInspection> inspect(
    String path, {
    String? originalName,
  }) async {
    final file = File(path);
    if (!await file.exists()) {
      return const DocumentFileInspection(
        status: DocumentFileStatus.corrupt,
        extension: '',
      );
    }
    final extension = _extension(originalName ?? path);
    final size = await file.length();
    if (size == 0 || size > maxBytes) {
      return DocumentFileInspection(
        status: DocumentFileStatus.corrupt,
        extension: extension,
      );
    }
    final header = await file
        .openRead(0, size < 4096 ? size : 4096)
        .fold<List<int>>(<int>[], (bytes, chunk) => bytes..addAll(chunk));
    final text = String.fromCharCodes(header);
    if (extension == '.pdf') {
      if (!text.startsWith('%PDF-')) {
        return DocumentFileInspection(
          status: DocumentFileStatus.corrupt,
          extension: extension,
        );
      }
      final tail = size <= 4096
          ? text
          : String.fromCharCodes(
              await file
                  .openRead(size - 4096, size)
                  .fold<List<int>>(
                    <int>[],
                    (bytes, chunk) => bytes..addAll(chunk),
                  ),
            );
      if (text.contains('/Encrypt') || tail.contains('/Encrypt')) {
        return DocumentFileInspection(
          status: DocumentFileStatus.passwordProtected,
          extension: extension,
        );
      }
      return DocumentFileInspection(
        status: DocumentFileStatus.readable,
        extension: extension,
      );
    }
    if (const ['.jpg', '.jpeg', '.png', '.webp'].contains(extension)) {
      final validImage =
          (extension == '.png' && _startsWith(header, [137, 80, 78, 71])) ||
          ((extension == '.jpg' || extension == '.jpeg') &&
              _startsWith(header, [255, 216, 255])) ||
          (extension == '.webp' &&
              text.startsWith('RIFF') &&
              text.contains('WEBP'));
      return DocumentFileInspection(
        status: validImage
            ? DocumentFileStatus.readable
            : DocumentFileStatus.corrupt,
        extension: extension,
      );
    }
    return DocumentFileInspection(
      status: DocumentFileStatus.unsupported,
      extension: extension,
    );
  }

  String _extension(String value) {
    final dot = value.lastIndexOf('.');
    return dot < 0 ? '' : value.substring(dot).toLowerCase();
  }

  bool _startsWith(List<int> value, List<int> prefix) {
    if (value.length < prefix.length) return false;
    for (var index = 0; index < prefix.length; index++) {
      if (value[index] != prefix[index]) return false;
    }
    return true;
  }
}
