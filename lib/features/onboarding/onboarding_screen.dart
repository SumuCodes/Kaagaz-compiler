import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/app_theme.dart';
import '../../app/strings.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final language = controller.language;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 28),
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppTheme.navy,
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: const Icon(
                    Icons.fact_check_outlined,
                    size: 34,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  tr(context, 'brand'),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 9),
                Text(
                  tr(context, 'tagline'),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 38),
                Text(
                  tr(context, 'onboardingTitle'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                Text(
                  tr(context, 'onboardingText'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                Text(
                  tr(context, 'selectLanguage'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'en', label: Text('English')),
                    ButtonSegment(value: 'hi', label: Text('हिन्दी')),
                  ],
                  selected: {language},
                  onSelectionChanged: (selection) {
                    controller.setLanguage(selection.first);
                  },
                ),
                const SizedBox(height: 20),
                _PrivacyNotice(language: language),
                const SizedBox(height: 26),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: controller.finishOnboarding,
                    child: Text(tr(context, 'continueLabel')),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  tr(context, 'disclaimer'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyNotice extends StatelessWidget {
  const _PrivacyNotice({required this.language});

  final String language;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1F5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lock_outline, color: AppTheme.teal),
          const SizedBox(width: 12),
          Expanded(child: Text(tr(context, 'privacyText'))),
        ],
      ),
    );
  }
}
