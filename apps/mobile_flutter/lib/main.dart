import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'screens/login_page.dart';
import 'screens/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Team102App());
}

class Team102App extends StatelessWidget {
  const Team102App({super.key});

  @override
  Widget build(BuildContext context) {
    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
        GoRoute(path: '/', builder: (_, __) => const HomePage()),
      ],
    );

    return MaterialApp.router(
      title: 'Queue Waiter',
      theme: ThemeData(useMaterial3: true),
      routerConfig: router,
    );
  }
}
