import 'package:flutter_test/flutter_test.dart';
import 'package:kaagaz_compiler/models/government_scheme.dart';
import 'package:kaagaz_compiler/services/government_directory_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'curated directory has sourced bilingual schemes and official links',
    () async {
      final directory = await const GovernmentDirectoryRepository().load();

      expect(directory.schemes.length, inInclusiveRange(25, 30));
      expect(
        directory.schemes.map((scheme) => scheme.id).toSet().length,
        directory.schemes.length,
      );
      expect(
        directory.schemes.every(
          (scheme) =>
              scheme.nameEn.isNotEmpty &&
              scheme.nameHi.isNotEmpty &&
              scheme.summaryEn.isNotEmpty &&
              scheme.summaryHi.isNotEmpty &&
              scheme.benefitTypes.isNotEmpty &&
              scheme.verificationNoteEn.isNotEmpty &&
              scheme.verificationNoteHi.isNotEmpty &&
              scheme.requirementsEn.length == scheme.requirementsHi.length &&
              scheme.documentsEn.length == scheme.documentsHi.length &&
              scheme.preparationSuggestionsEn.length ==
                  scheme.preparationSuggestionsHi.length &&
              scheme.sourceName.isNotEmpty &&
              scheme.sourceUrl.scheme == 'https' &&
              (scheme.sourceUrl.host.endsWith('.gov.in') ||
                  scheme.sourceUrl.host.endsWith('.nic.in') ||
                  scheme.sourceUrl.host == 'www.mudra.org.in'),
        ),
        isTrue,
      );
      expect(
        directory.schemes.map((scheme) => scheme.category).toSet(),
        containsAll(SchemeCategory.values),
      );
      expect(
        directory.schemes.any((scheme) => scheme.id == 'up-cm-kamal'),
        isTrue,
      );
      expect(
        directory.schemes.map((scheme) => scheme.id),
        containsAll([
          'pm-mudra',
          'kisan-credit-card',
          'pmegp',
          'pmay-gramin',
          'pmfby',
        ]),
      );
      expect(
        directory.stateServices.map((service) => service.stateId).toSet(),
        containsAll(['HP', 'UP', 'RJ', 'HR', 'PB', 'DL']),
      );
      expect(
        directory.stateServices.every(
          (service) =>
              service.nameEn.isNotEmpty &&
              service.nameHi.isNotEmpty &&
              service.descriptionEn.isNotEmpty &&
              service.descriptionHi.isNotEmpty,
        ),
        isTrue,
      );
    },
  );
}
