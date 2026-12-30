import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/services/document_file_inspector.dart';

void main() {
  test('rejects a PDF that is not a PDF', () async {
    final file = File('${Directory.systemTemp.path}/not-a-pdf.txt')
      ..writeAsBytesSync(<int>[1, 2, 3]);
    addTearDown(() => file.delete().catchError((_) => file));

    final result = await const DocumentFileInspector().inspect(
      file.path,
      originalName: 'document.pdf',
    );
    expect(result.status, DocumentFileStatus.corrupt);
  });

  test('recognizes a readable PDF header', () async {
    final file = File('${Directory.systemTemp.path}/valid-document.pdf')
      ..writeAsStringSync('%PDF-1.7\n');
    addTearDown(() => file.delete().catchError((_) => file));

    final result = await const DocumentFileInspector().inspect(file.path);
    expect(result.status, DocumentFileStatus.readable);
  });
}
