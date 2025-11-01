import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  User? get _user => FirebaseAuth.instance.currentUser;

  // e.g. turn "ellek3@uiuc.edu" -> "ellek3"
  String _localPart(String? email) {
    if (email == null || !email.contains('@')) return 'No name set';
    return email.split('@').first;
  }

  String get _displayName {
    final u = _user;
    if (u == null) return 'No name set';
    if ((u.displayName ?? '').isNotEmpty) return u.displayName!;
    return _localPart(u.email);
  }

  Future<void> _editName() async {
    final u = _user;
    if (u == null) return;

    final controller = TextEditingController(text: _displayName);

    final newName = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Edit name'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'Enter your name'),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(controller.text.trim()),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (newName == null || newName.isEmpty) return;

    await u.updateDisplayName(newName);
    await u.reload();
    setState(() {}); // refresh UI
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = _user?.email ?? 'No email';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          leading: const Icon(Icons.person_rounded),
          title: Text(_displayName),
          subtitle: Text(email),
          trailing: IconButton(
            icon: const Icon(Icons.edit),
            onPressed: _editName,
          ),
        ),
        const Divider(),
        const ListTile(
          leading: Icon(Icons.notifications_active_rounded),
          title: Text('Notifications'),
        ),
        const ListTile(
          leading: Icon(Icons.tune_rounded),
          title: Text('Settings'),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.logout_rounded),
          title: const Text('Log out'),
          onTap: _logout,
        ),
      ],
    );
  }
}