import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/strings.dart';
import '../cases/cases_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../settings/settings_screen.dart';
import '../correction_planner/action_plan_screen.dart';
import '../schemes/government_directory_screen.dart';
import '../../models/government_scheme.dart';
import '../cases/case_screens.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  Widget _navigationIcon(IconData icon, {required bool selected}) =>
      AnimatedScale(
        scale: selected ? 1.12 : 1,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        child: Icon(icon),
      );

  @override
  void initState() {
    super.initState();
    widget.controller.setHomeHandler(_returnHome);
  }

  @override
  void dispose() {
    widget.controller.setHomeHandler(null);
    super.dispose();
  }

  void _returnHome() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (mounted) setState(() => _selectedIndex = 0);
  }

  Future<void> _startNewCase() async {
    final scheme = await Navigator.of(context).push<GovernmentScheme>(
      MaterialPageRoute<GovernmentScheme>(
        builder: (_) => GovernmentDirectoryScreen(
          controller: widget.controller,
          onOpenCases: () => Navigator.of(context).pop(),
          onSelectScheme: (selected) => Navigator.of(context).pop(selected),
        ),
      ),
    );
    if (!mounted || scheme == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CaseFormScreen(
          controller: widget.controller,
          initialScheme: scheme,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(
        controller: widget.controller,
        onNewCase: _startNewCase,
        onOpenCases: () => setState(() => _selectedIndex = 1),
        onOpenSchemes: () => setState(() => _selectedIndex = 2),
      ),
      CasesScreen(controller: widget.controller, onNewCase: _startNewCase),
      GovernmentDirectoryScreen(
        controller: widget.controller,
        onOpenCases: () => setState(() => _selectedIndex = 1),
        onSelectScheme: (scheme) => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => CaseFormScreen(
              controller: widget.controller,
              initialScheme: scheme,
            ),
          ),
        ),
      ),
      ActionPlanHomeScreen(controller: widget.controller),
      SettingsScreen(controller: widget.controller),
    ];
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _selectedIndex, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          NavigationDestination(
            icon: _navigationIcon(
              Icons.space_dashboard_outlined,
              selected: false,
            ),
            selectedIcon: _navigationIcon(
              Icons.space_dashboard,
              selected: true,
            ),
            label: tr(context, 'dashboard'),
          ),
          NavigationDestination(
            icon: _navigationIcon(Icons.folder_outlined, selected: false),
            selectedIcon: _navigationIcon(Icons.folder, selected: true),
            label: tr(context, 'cases'),
          ),
          NavigationDestination(
            icon: _navigationIcon(Icons.explore_outlined, selected: false),
            selectedIcon: _navigationIcon(Icons.explore, selected: true),
            label: tr(context, 'schemeDirectoryShort'),
          ),
          NavigationDestination(
            icon: _navigationIcon(Icons.route_outlined, selected: false),
            selectedIcon: _navigationIcon(Icons.route, selected: true),
            label: tr(context, 'plans'),
          ),
          NavigationDestination(
            icon: _navigationIcon(Icons.tune_outlined, selected: false),
            selectedIcon: _navigationIcon(Icons.tune, selected: true),
            label: tr(context, 'settings'),
          ),
        ],
      ),
    );
  }
}
