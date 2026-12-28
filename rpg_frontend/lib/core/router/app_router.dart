import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rpg_frontend/presentation/screens/dashboard/dashboard_screen.dart';
import 'package:rpg_frontend/presentation/screens/quests/quests_screen.dart';
import 'package:rpg_frontend/presentation/screens/character/character_screen.dart';
import 'package:rpg_frontend/presentation/screens/inventory/inventory_screen.dart';
import 'package:rpg_frontend/presentation/screens/arena/arena_screen.dart';
import 'package:rpg_frontend/presentation/screens/auth/login_screen.dart';
import 'package:rpg_frontend/presentation/widgets/scaffold_with_nav_bar.dart';
import 'package:rpg_frontend/presentation/providers/auth_provider.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorDashboardKey =
    GlobalKey<NavigatorState>(debugLabel: 'shellDashboard');
final _shellNavigatorQuestsKey =
    GlobalKey<NavigatorState>(debugLabel: 'shellQuests');
final _shellNavigatorCharacterKey =
    GlobalKey<NavigatorState>(debugLabel: 'shellCharacter');
final _shellNavigatorInventoryKey =
    GlobalKey<NavigatorState>(debugLabel: 'shellInventory');
final _shellNavigatorArenaKey =
    GlobalKey<NavigatorState>(debugLabel: 'shellArena');

final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateChangesProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/dashboard',
    redirect: (context, state) {
      // If auth state is still loading, don't redirect yet
      if (authState.isLoading) return null;

      final isAuth = authState.value != null;
      final isLoggingIn = state.matchedLocation == '/login';

      if (!isAuth && !isLoggingIn) {
        return '/login'; // Kick to login if not authenticated
      }
      if (isAuth && isLoggingIn) {
        return '/dashboard'; // Kick to dashboard if already logged in
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return ScaffoldWithNavBar(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            navigatorKey: _shellNavigatorDashboardKey,
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorQuestsKey,
            routes: [
              GoRoute(
                path: '/quests',
                builder: (context, state) => const QuestsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorCharacterKey,
            routes: [
              GoRoute(
                path: '/character',
                builder: (context, state) => const CharacterScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorInventoryKey,
            routes: [
              GoRoute(
                path: '/inventory',
                builder: (context, state) => const InventoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorArenaKey,
            routes: [
              GoRoute(
                path: '/arena',
                builder: (context, state) => const ArenaScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
