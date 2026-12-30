import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/strings.dart';
import '../cases/cases_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../settings/settings_screen.dart';
import '../correction_planner/action_plan_screen.dart';
import '../schemes/government_directory_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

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

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(
        controller: widget.controller,
        onOpenCases: () => setState(() => _selectedIndex = 1),
        onOpenSchemes: () => setState(() => _selectedIndex = 2),
      ),
      CasesScreen(controller: widget.controller),
      GovernmentDirectoryScreen(
        controller: widget.controller,
        onOpenCases: () => setState(() => _selectedIndex = 1),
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
            icon: const Icon(Icons.space_dashboard_outlined),
            selectedIcon: const Icon(Icons.space_dashboard),
            label: tr(context, 'dashboard'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.folder_outlined),
            selectedIcon: const Icon(Icons.folder),
            label: tr(context, 'cases'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.explore_outlined),
            selectedIcon: const Icon(Icons.explore),
            label: tr(context, 'schemeDirectoryShort'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.route_outlined),
            selectedIcon: const Icon(Icons.route),
            label: tr(context, 'plans'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.tune_outlined),
            selectedIcon: const Icon(Icons.tune),
            label: tr(context, 'settings'),
          ),
        ],
      ),
    );
  }
}
