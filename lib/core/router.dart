import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/remote/lookup_result.dart';
import '../features/detail/coffee_detail_screen.dart';
import '../features/edit/coffee_edit_screen.dart';
import '../features/library/library_screen.dart';
import '../features/lookup/lookup_screen.dart';
import '../features/scanner/scanner_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/stats/stats_screen.dart';

final appRouter = GoRouter(
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _HomeShell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/', builder: (_, _) => const LibraryScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/stats', builder: (_, _) => const StatsScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
        ]),
      ],
    ),
    GoRoute(
      path: '/coffee/:id',
      builder: (_, state) =>
          CoffeeDetailScreen(
        coffeeId: int.parse(state.pathParameters['id']!),
        openPurchase: state.uri.queryParameters['purchase'] == '1',
      ),
    ),
    GoRoute(
      path: '/coffee/:id/edit',
      builder: (_, state) =>
          CoffeeEditScreen(coffeeId: int.parse(state.pathParameters['id']!)),
    ),
    GoRoute(
      path: '/add',
      builder: (_, state) =>
          CoffeeEditScreen(prefill: state.extra as LookupResult?),
    ),
    GoRoute(path: '/scan', builder: (_, _) => const ScannerScreen()),
    GoRoute(
      path: '/lookup',
      builder: (_, state) =>
          LookupScreen(initialQuery: state.uri.queryParameters['q']),
    ),
  ],
);

class _HomeShell extends StatelessWidget {
  const _HomeShell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.coffee_outlined),
            selectedIcon: Icon(Icons.coffee),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Stats',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
