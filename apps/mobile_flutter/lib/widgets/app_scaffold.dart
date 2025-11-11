import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'active_membership_banner.dart';

class AppScaffold extends StatelessWidget {
  const AppScaffold({super.key, required this.child});
  final Widget child;

  static const _tabs = <_TabItem>[
    _TabItem(path: '/', icon: Icons.home_rounded, label: 'Home'),
    _TabItem(path: '/queues', icon: Icons.hourglass_bottom_rounded, label: 'Queues'),
    _TabItem(path: '/favorites', icon: Icons.star_rounded, label: 'Favorites'),
    _TabItem(path: '/explore', icon: Icons.explore_rounded, label: 'Explore'),
    _TabItem(path: '/profile', icon: Icons.person_rounded, label: 'Profile'),
  ];

  int _indexForLocation(String location) {
    final idx = _tabs.indexWhere((t) => location == t.path);
    return idx == -1 ? 0 : idx;
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    final currentIndex = _indexForLocation(location);

    return Scaffold(
      body: SafeArea(
        child: child,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (i) => context.go(_tabs[i].path),
        destinations: _tabs
            .map((t) => NavigationDestination(icon: Icon(t.icon), label: t.label))
            .toList(),
        height: 64,
      ),
    );
  }
}

class _TabItem {
  final String path;
  final IconData icon;
  final String label;
  const _TabItem({required this.path, required this.icon, required this.label});
}

