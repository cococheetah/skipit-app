import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'screens/login_page.dart';
import 'screens/signup_page.dart';
import 'screens/home_page.dart';
import 'screens/explore_page.dart';
import 'screens/favorites_page.dart';
import 'screens/my_queues_page.dart';
import 'screens/profile_page.dart';
import 'widgets/app_scaffold.dart';

class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    _subscription = stream.asBroadcastStream().listen((_) {
      notifyListeners();
    });
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If a default app already exists (e.g., macOS auto-config), just use it.
  if (Firebase.apps.isEmpty) {
    if (kIsWeb || Platform.isAndroid) {
      // Web/Android need explicit options from firebase_options.dart
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } else {
      // iOS/macOS can auto-configure from GoogleService-Info.plist
      // Use no options to attach to the natively configured app.
      await Firebase.initializeApp();
    }
  } else {
    // Ensure we bind to the existing default app (avoid duplicate-app)
    Firebase.app();
  }

  runApp(const Team102App());
}


class Team102App extends StatelessWidget {
  const Team102App({super.key});

  @override
  Widget build(BuildContext context) {
    final router = GoRouter(
      // helpful router logging
      debugLogDiagnostics: true,

      // make login the first screen
      initialLocation: '/login',

      // rebuild when auth state changes
      refreshListenable:
          GoRouterRefreshStream(FirebaseAuth.instance.authStateChanges()),

      // safe redirect (avoids loops)
      redirect: (context, state) {
        final user = FirebaseAuth.instance.currentUser;

        // Where are we going?
        final loc = state.matchedLocation; // more reliable than uri.toString()
        final goingAuth = loc == '/login' || loc == '/signup';

        if (user == null) {
          // not signed in → only allow auth pages
          return goingAuth ? null : '/login';
        }

        // signed in → don't allow auth pages
        if (goingAuth) return '/';

        // no redirect
        return null;
      },

      routes: [
        // auth
        GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
        GoRoute(path: '/signup', builder: (_, __) => const SignUpPage()),

        // everything else lives under the shell
        ShellRoute(
          builder: (context, state, child) => AppScaffold(child: child),
          routes: [
            GoRoute(path: '/', builder: (_, __) => const HomePage()),
            GoRoute(path: '/queues', builder: (_, __) => const MyQueuesPage()),
            GoRoute(path: '/favorites', builder: (_, __) => const FavoritesPage()),
            GoRoute(path: '/explore', builder: (_, __) => const ExplorePage()),
            GoRoute(path: '/profile', builder: (_, __) => const ProfilePage()),
          ],
        ),
      ],
    );


    return MaterialApp.router(
      title: 'SkipIt',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF6C7EF2)),
      routerConfig: router,
    );
  }
}
