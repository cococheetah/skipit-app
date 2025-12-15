import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:go_router/go_router.dart';

// these are the different pages we use 
import 'screens/login_page.dart';
import 'screens/welcome_page.dart';
import 'screens/signup_page.dart';
import 'screens/home_page.dart';
import 'screens/explore_page.dart';
import 'screens/favorites_page.dart';
import 'screens/profile_page.dart';
import 'screens/business_signup_page.dart';
import 'screens/business_home_page.dart';
import 'screens/business_settings_page.dart';
import 'widgets/app_scaffold.dart';

// entry point for the whole app and where we wire up routing
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const Team102App());
}

// root widget for SkipIt, holds the GoRouter and theme
class Team102App extends StatelessWidget {
  const Team102App({super.key});

  @override
  Widget build(BuildContext context) {
    // all navigation is defined here so screens can stay focused on UI
    final router = GoRouter(
      initialLocation: '/welcome',
      routes: [
        GoRoute(path: '/welcome', builder: (_, __) => const WelcomePage()),
        GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
        GoRoute(path: '/signup', builder: (_, __) => const SignUpPage()),
        GoRoute(path: '/business-signup', builder: (_, __) => const BusinessSignUpPage()),
        GoRoute(path: '/business-home', builder: (_, __) => const BusinessHomePage()),
        GoRoute(
          path: '/business-settings',
          pageBuilder: (context, state) => CustomTransitionPage(
            child: const BusinessSettingsPage(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              final curved =
                  CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
              final offset =
                  Tween(begin: const Offset(1, 0), end: Offset.zero)
                      .animate(curved);
              return SlideTransition(
                position: offset,
                child: child,
              );
            },
          ),
        ),
      
        // shell with bottom navigation tabs for the main customer experience
        ShellRoute(
          builder: (context, state, child) => AppScaffold(child:child), 
          routes: [
            GoRoute(path: '/', builder: (_, __) => const HomePage(
  userName: "Jane Doe",
  queues: ["CS Office Hours", "Gym Equipment", "Dining Hall Pickup"],
)),
            GoRoute(path: '/favorites', builder: (_, __) => const FavoritesPage()),
            GoRoute(path: '/explore', builder: (_, __) => const ExplorePage()),
            GoRoute(path: '/profile', builder: (_, __) => const ProfilePage())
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