/// Masks Aadhaar and bank-like numeric identifiers before display or storage.
/// The last four digits remain available for recognition.
String maskSensitiveNumbers(String value) {
  return value.replaceAllMapped(RegExp(r'(?:\d[ -]?){8,17}\d'), (match) {
    final digits = match.group(0)!.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 9) return match.group(0)!;
    return '${'•' * (digits.length - 4)}${digits.substring(digits.length - 4)}';
  });
}
