import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';

import '../features/onboarding/onboarding_screen.dart';
import '../features/shell/main_shell.dart';
import 'app_controller.dart';
import 'app_theme.dart';
import 'strings.dart';

class KaagazApp extends StatefulWidget {
  const KaagazApp({super.key});

  @override
  State<KaagazApp> createState() => _KaagazAppState();
}

class _KaagazAppState extends State<KaagazApp> {
  late final AppController _controller;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _controller = AppController();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _controller.initialize();
    } on Object catch (error) {
      if (mounted) setState(() => _loadError = error);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (context) => tr(context, 'brand'),
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: Locale(_controller.language),
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: _loadError != null
            ? Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '${tr(context, 'loadError')}: $_loadError',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            : _controller.loading
            ? const SplashScreen()
            : _controller.onboardingComplete
            ? MainShell(controller: _controller)
            : OnboardingScreen(controller: _controller),
      ),
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppTheme.navy,
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(
                Icons.fact_check_outlined,
                color: Colors.white,
                size: 38,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              tr(context, 'brand'),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 20),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      ),
    );
  }
}
