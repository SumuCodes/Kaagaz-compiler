import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/services/correction_planner.dart';

PlannerAction _action(
  String id, {
  List<String> prerequisites = const [],
  int priority = 1,
}) {
  return PlannerAction(
    id: id,
    description: id,
    descriptionHi: id,
    jurisdiction: 'Uttar Pradesh',
    scheme: 'PM-Kisan',
    relevantDocument: 'Name',
    prerequisites: prerequisites,
    office: 'Authority',
    officeHi: 'Authority',
    preparation: 'Ask requirements',
    preparationHi: 'Ask requirements',
    sourceUrl: 'https://pmkisan.gov.in/',
    verificationStatus: 'illustrative_demo',
    effectiveDate: null,
    lastVerified: null,
    priority: priority,
  );
}

void main() {
  const planner = CorrectionPlanner();

  test('orders actions only after their dependencies', () {
    final ordered = planner.orderActions([
      _action('third', prerequisites: ['second'], priority: 1),
      _action('second', prerequisites: ['first'], priority: 2),
      _action('first', priority: 3),
    ]);

    expect(ordered.map((action) => action.id), ['first', 'second', 'third']);
  });

  test('rejects missing dependencies and dependency cycles', () {
    expect(
      () => planner.validateDependencies([
        _action('orphan', prerequisites: ['missing']),
      ]),
      throwsFormatException,
    );
    expect(
      () => planner.validateDependencies([
        _action('one', prerequisites: ['two']),
        _action('two', prerequisites: ['one']),
      ]),
      throwsFormatException,
    );
  });
}
