import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/location.dart';

class LocationRepository {
  const LocationRepository();

  Future<LocationCatalog> load() async {
    final contents = await rootBundle.loadString(
      'assets/data/india_states_districts.json',
    );
    final decoded = jsonDecode(contents) as Map<String, dynamic>;
    return LocationCatalog.fromJson(decoded);
  }
}
