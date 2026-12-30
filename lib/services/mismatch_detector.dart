import 'dart:convert';

import '../models/beneficiary_case.dart';

enum MatchCategory { exact, normalized, possibleVariation, discrepancy }

class FieldComparison {
  const FieldComparison({
    required this.field,
    required this.leftDocument,
    required this.rightDocument,
    required this.leftValue,
    required this.rightValue,
    required this.category,
    required this.explanation,
    required this.similarity,
    this.stateId,
    this.scheme,
  });

  final String field;
  final DocumentType leftDocument;
  final DocumentType rightDocument;
  final String leftValue;
  final String rightValue;
  final MatchCategory category;
  final String explanation;
  final double similarity;
  final String? stateId;
  final String? scheme;

  String get reviewKey => jsonEncode([
    field,
    leftDocument.name,
    rightDocument.name,
    leftValue,
    rightValue,
  ]);

  bool get needsAttention =>
      category == MatchCategory.possibleVariation ||
      category == MatchCategory.discrepancy;
}

class MismatchDetector {
  const MismatchDetector();

  static const Map<String, String> _hindiToLatin = {
    'रमेश': 'ramesh',
    'कुमार': 'kumar',
    'सुरेश': 'suresh',
    'मोहन': 'mohan',
    'श्याम': 'shyam',
    'राम': 'ram',
    'सिंह': 'singh',
    'देवी': 'devi',
    'गुप्ता': 'gupta',
  };

  String normalizeName(String value) {
    final words = value
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}\s]', unicode: true), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .map((word) => _hindiToLatin[word] ?? word);
    return words.join(' ');
  }

  List<FieldComparison> compareCase(
    BeneficiaryCase beneficiaryCase, {
    Set<DocumentType>? includedTypes,
  }) {
    final records = beneficiaryCase.documents.values
        .where(
          (record) =>
              (includedTypes == null || includedTypes.contains(record.type)) &&
              record.status == DocumentStatus.available &&
              (record.name.trim().isNotEmpty ||
                  record.fatherName.trim().isNotEmpty ||
                  record.address.trim().isNotEmpty),
        )
        .toList();
    final comparisons = <FieldComparison>[];
    for (var leftIndex = 0; leftIndex < records.length; leftIndex++) {
      for (
        var rightIndex = leftIndex + 1;
        rightIndex < records.length;
        rightIndex++
      ) {
        final left = records[leftIndex];
        final right = records[rightIndex];
        for (final field in ['name', 'fatherName', 'address']) {
          final leftValue = _fieldValue(left, field);
          final rightValue = _fieldValue(right, field);
          if (leftValue.trim().isEmpty || rightValue.trim().isEmpty) continue;
          comparisons.add(
            compareValues(
              field: field,
              leftDocument: left.type,
              rightDocument: right.type,
              leftValue: leftValue,
              rightValue: rightValue,
              stateId: beneficiaryCase.stateId,
              scheme: beneficiaryCase.scheme,
            ),
          );
        }
      }
    }
    return comparisons;
  }

  FieldComparison compareValues({
    required String field,
    required DocumentType leftDocument,
    required DocumentType rightDocument,
    required String leftValue,
    required String rightValue,
    String? stateId,
    String? scheme,
  }) {
    final left = normalizeName(leftValue);
    final right = normalizeName(rightValue);
    final category = _category(leftValue, rightValue, left, right);
    final explanation = switch (category) {
      MatchCategory.exact => 'The entered values match exactly.',
      MatchCategory.normalized =>
        'The values match after case, spacing, or punctuation normalization.',
      MatchCategory.possibleVariation => 'This may be an abbreviation or transliteration variation; verify the intended identity.',
      MatchCategory.discrepancy =>
        'The values differ; a person should review both original documents.',
    };
    return FieldComparison(
      field: field,
      leftDocument: leftDocument,
      rightDocument: rightDocument,
      leftValue: leftValue,
      rightValue: rightValue,
      category: category,
      explanation: explanation,
      similarity: _similarity(left, right),
      stateId: stateId,
      scheme: scheme,
    );
  }

  String _fieldValue(DocumentRecord record, String field) => switch (field) {
    'name' => record.name,
    'fatherName' => record.fatherName,
    'address' => record.address,
    _ => '',
  };

  MatchCategory _category(
    String rawLeft,
    String rawRight,
    String left,
    String right,
  ) {
    if (rawLeft == rawRight) return MatchCategory.exact;
    if (_containsHindi(rawLeft) || _containsHindi(rawRight)) {
      if (left == right) return MatchCategory.possibleVariation;
    }
    if (left == right) return MatchCategory.normalized;
    if (_hasSameTokens(left, right)) return MatchCategory.possibleVariation;
    if (_similarity(left, right) >= 0.72) {
      return MatchCategory.possibleVariation;
    }
    return MatchCategory.discrepancy;
  }

  bool _containsHindi(String value) =>
      RegExp(r'[\u0900-\u097F]').hasMatch(value);

  bool _hasSameTokens(String left, String right) {
    final leftWords = left.split(' ');
    final rightWords = right.split(' ');
    if (leftWords.length != rightWords.length) return false;
    for (var index = 0; index < leftWords.length; index++) {
      final a = leftWords[index];
      final b = rightWords[index];
      if (a == b) continue;
      if (a.length == 1 && b.startsWith(a) ||
          b.length == 1 && a.startsWith(b)) {
        continue;
      }
      return false;
    }
    return true;
  }

  double _similarity(String left, String right) {
    if (left.isEmpty || right.isEmpty) return 0;
    final distance = _levenshtein(left, right);
    return 1 -
        distance / (left.length > right.length ? left.length : right.length);
  }

  int _levenshtein(String left, String right) {
    var previous = List<int>.generate(right.length + 1, (index) => index);
    for (var row = 1; row <= left.length; row++) {
      final current = List<int>.filled(right.length + 1, 0)..[0] = row;
      for (var column = 1; column <= right.length; column++) {
        final substitutionCost =
            left.codeUnitAt(row - 1) == right.codeUnitAt(column - 1) ? 0 : 1;
        current[column] = [
          current[column - 1] + 1,
          previous[column] + 1,
          previous[column - 1] + substitutionCost,
        ].reduce((a, b) => a < b ? a : b);
      }
      previous = current;
    }
    return previous.last;
  }
}
