import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/government_scheme.dart';

class GovernmentDirectoryRepository {
  const GovernmentDirectoryRepository();

  Future<GovernmentDirectory> load() async {
    final source = await rootBundle.loadString(
      'assets/data/government_directory.json',
    );
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException(
        'Government directory must be a JSON object.',
      );
    }
    return GovernmentDirectory.fromJson(Map<String, dynamic>.from(decoded));
  }
}
