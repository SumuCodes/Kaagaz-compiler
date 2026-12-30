import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OfflineOcrResult {
  const OfflineOcrResult({required this.text, required this.confidence});

  final String text;
  final double confidence;
}

class OfflineOcrService {
  const OfflineOcrService();

  Future<OfflineOcrResult?> extract(
    String path, {
    bool devanagari = false,
  }) async {
    if (!Platform.isAndroid && !Platform.isIOS) return null;
    final recognizer = TextRecognizer(
      script: devanagari
          ? TextRecognitionScript.devanagiri
          : TextRecognitionScript.latin,
    );
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(path),
      );
      final text = result.text.trim();
      if (text.isEmpty) return const OfflineOcrResult(text: '', confidence: 0);
      return OfflineOcrResult(text: text, confidence: _confidence(result));
    } finally {
      await recognizer.close();
    }
  }

  double _confidence(RecognizedText result) {
    final lines = result.blocks.expand((block) => block.lines).toList();
    if (lines.isEmpty) return 0;
    final nonEmpty = lines.where((line) => line.text.trim().isNotEmpty).length;
    return (nonEmpty / lines.length).clamp(0, 1).toDouble();
  }
}
