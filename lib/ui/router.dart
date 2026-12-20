/// go_router configuration: a 3-branch shell (Jars, Progress, You) plus
/// pushed jar and transfer routes, keeping legacy `/activity`, `/stats` and
/// `/profile` redirects and the `?action=deposit` deep-link convention.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'screens/home_screen.dart';
import 'screens/jar_detail_screen.dart';
import 'screens/new_jar_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/tab_shell.dart';
import 'screens/transfer_hub_screen.dart';
import 'screens/transfer_receive_screen.dart';
import 'screens/transfer_send_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => TabShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/progress',
                builder: (context, state) => ProgressScreen(
                  focusActivity:
                      state.uri.queryParameters['section'] == 'activity',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/you',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/activity',
        redirect: (context, state) => '/progress?section=activity',
      ),
      GoRoute(path: '/stats', redirect: (context, state) => '/progress'),
      GoRoute(path: '/profile', redirect: (context, state) => '/you'),
      GoRoute(
        path: '/jar/new',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const NewJarScreen(),
          transitionsBuilder: _slideFromBottom,
        ),
      ),
      GoRoute(
        path: '/jar/:id',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: JarDetailScreen(
            jarId: state.pathParameters['id']!,
            autoDeposit: state.uri.queryParameters['action'] == 'deposit',
          ),
          transitionsBuilder: _slideFromRight,
        ),
      ),
      GoRoute(
        path: '/transfer',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const TransferHubScreen(),
          transitionsBuilder: _slideFromRight,
        ),
      ),
      GoRoute(
        path: '/transfer/send',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const TransferSendScreen(),
          transitionsBuilder: _slideFromRight,
        ),
      ),
      GoRoute(
        path: '/transfer/receive',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const TransferReceiveScreen(),
          transitionsBuilder: _slideFromRight,
        ),
      ),
    ],
  );
});

Widget _slideFromRight(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
  return SlideTransition(
    position: Tween<Offset>(
      begin: const Offset(0.06, 0),
      end: Offset.zero,
    ).animate(curved),
    child: FadeTransition(
      opacity: Tween<double>(begin: 0.4, end: 1).animate(curved),
      // Pushed routes have no Scaffold; Material keeps text styling sane.
      child: Material(type: MaterialType.transparency, child: child),
    ),
  );
}

Widget _slideFromBottom(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
  return SlideTransition(
    position: Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(curved),
    child: FadeTransition(
      opacity: Tween<double>(begin: 0.4, end: 1).animate(curved),
      child: Material(type: MaterialType.transparency, child: child),
    ),
  );
}
