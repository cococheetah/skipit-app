import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(leading: Icon(Icons.person_rounded), title: Text('Jane Doe'), subtitle: Text('janeDoe@email.com')),
        Divider(),
        ListTile(leading: Icon(Icons.notifications_active_rounded), title: Text('Notifications')),
        ListTile(leading: Icon(Icons.tune_rounded), title: Text('Settings')),
        Divider(),
        ListTile(
          leading: Icon(Icons.logout_rounded), 
          title: Text('Log out'),
          onTap: () {
            // do the logout process
            context.go('/login');
          },
        ),
      ],
    );
  }
}