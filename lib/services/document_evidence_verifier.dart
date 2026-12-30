import 'package:pdfrx/pdfrx.dart';

import '../models/beneficiary_case.dart';
import 'mismatch_detector.dart';
import 'offline_ocr_service.dart';
import 'image_storage_service.dart';

enum EvidenceVerificationStatus {
  notAttached,
  manualConfirmed,
  pendingReview,
  mismatch,
  wrongDocument,
  matched,
}

class EvidenceVerificationResult {
  const EvidenceVerificationResult({
    required this.status,
    this.note = '',
    this.extractedText = '',
    this.confidence,
  });

  final EvidenceVerificationStatus status;
  final String note;
  final String extractedText;
  final double? confidence;
}

/// Verifies file evidence against the values entered by the user.
/// PDFs with selectable text are checked offline. Images require the user to
/// confirm the displayed fields until an OCR provider is installed.
class DocumentEvidenceVerifier {
  const DocumentEvidenceVerifier();

  Future<EvidenceVerificationResult> verify(
    DocumentRecord record,
    String beneficiaryName,
  ) async {
    if (record.imagePath == null || record.imagePath!.trim().isEmpty) {
      return EvidenceVerificationResult(
        status: record.confirmed
            ? EvidenceVerificationStatus.manualConfirmed
            : EvidenceVerificationStatus.notAttached,
      );
    }
    final readablePath = await ImageStorageService().readablePath(
      record.imagePath!,
    );
    if (!readablePath.toLowerCase().endsWith('.pdf')) {
      final ocr = await const OfflineOcrService().extract(
        readablePath,
        devanagari: RegExp(r'[\u0900-\u097F]').hasMatch(beneficiaryName),
      );
      if (ocr != null && ocr.text.isNotEmpty) {
        return _evaluateText(record, beneficiaryName, ocr.text, ocr.confidence);
      }
      return EvidenceVerificationResult(
        status: EvidenceVerificationStatus.pendingReview,
        note: 'Photo attached. Review the visible document and confirm that it is the selected document type and contains the entered information.',
      );
    }
    PdfDocument? document;
    try {
      document = await PdfDocument.openFile(readablePath);
      final extracted = <String>[];
      for (final page in document.pages) {
        final text = await page.loadText();
        if (text != null && text.fullText.trim().isNotEmpty) {
          extracted.add(text.fullText);
        }
      }
      final allText = extracted.join(' ');
      if (allText.trim().isEmpty) {
        return EvidenceVerificationResult(
          status: EvidenceVerificationStatus.pendingReview,
          note:
              'This PDF has no selectable text. Review the document manually.',
        );
      }
      return _evaluateText(record, beneficiaryName, allText, 1);
    } on Object {
      return const EvidenceVerificationResult(
        status: EvidenceVerificationStatus.pendingReview,
        note: 'The PDF could not be read. Review it manually or choose another file.',
      );
    } finally {
      await document?.dispose();
    }
  }

  EvidenceVerificationResult _evaluateText(
    DocumentRecord record,
    String beneficiaryName,
    String text,
    double confidence,
  ) {
    if (!_containsExpectedDocumentType(record.type, text)) {
      return EvidenceVerificationResult(
        status: EvidenceVerificationStatus.wrongDocument,
        note: 'The uploaded file does not appear to be the selected document type.',
        extractedText: text,
        confidence: confidence,
      );
    }
    final expected = const MismatchDetector().normalizeName(beneficiaryName);
    final actual = const MismatchDetector().normalizeName(text);
    if (expected.isNotEmpty && actual.contains(expected)) {
      return EvidenceVerificationResult(
        status: EvidenceVerificationStatus.matched,
        extractedText: text,
        confidence: confidence,
      );
    }
    return EvidenceVerificationResult(
      status: EvidenceVerificationStatus.mismatch,
      note: 'The beneficiary name entered in Kaagaz was not found in the uploaded file.',
      extractedText: text,
      confidence: confidence,
    );
  }

  bool _containsExpectedDocumentType(DocumentType type, String text) {
    final value = text.toLowerCase();
    final keywords = switch (type) {
      DocumentType.aadhaar => ['aadhaar', 'uidai', 'unique identification'],
      DocumentType.bankPassbook => ['bank', 'account', 'ifsc', 'passbook'],
      DocumentType.khatauni => ['khatauni', 'khasra', 'land record', 'revenue'],
    };
    return keywords.any(value.contains);
  }
}
