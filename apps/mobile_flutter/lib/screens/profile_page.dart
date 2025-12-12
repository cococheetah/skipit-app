import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';

// simple profile tab where the user can tweak their display name and log out
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  User? get _user => FirebaseAuth.instance.currentUser;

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
          backgroundColor: const Color(0xFF1C2D4A),
          title: const Text(
            'Edit Name',
            style: TextStyle(color: Colors.white),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              hintText: 'Enter your name',
              hintStyle: TextStyle(color: Colors.white70),
              enabledBorder:
                  UnderlineInputBorder(borderSide: BorderSide(color: Colors.white54)),
              focusedBorder:
                  UnderlineInputBorder(borderSide: BorderSide(color: Colors.white)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text(
                'Save',
                style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4A90E2)),
              ),
            ),
          ],
        );
      },
    );

    if (newName == null || newName.isEmpty) return;

    await u.updateDisplayName(newName);
    await u.reload();
    setState(() {});
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final email = _user?.email ?? 'No email';

    return Container(
      color: const Color(0xFF0A1A2F),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF1C2D4A),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: Color(0xFF4A90E2),
                  child: Icon(Icons.person_rounded, size: 40, color: Colors.white),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _displayName,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        email,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _editName,
                  icon: const Icon(Icons.edit, color: Colors.white70),
                )
              ],
            ),
          ),

          const SizedBox(height: 24),

          _sectionTitle('Preferences'),

          _menuTile(
            icon: Icons.notifications_active_rounded,
            title: 'Notifications',
          ),
          _menuTile(
            icon: Icons.tune_rounded,
            title: 'Settings',
          ),

          const SizedBox(height: 24),

          _sectionTitle('Account'),
          _menuTile(
            icon: Icons.logout_rounded,
            title: 'Log Out',
            color: Colors.red[300],
            onTap: _logout,
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 13,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _menuTile({
    required IconData icon,
    required String title,
    Color? color,
    VoidCallback? onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1C2D4A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Icon(icon, color: color ?? Colors.white),
        title: Text(
          title,
          style: TextStyle(
            color: color ?? Colors.white,
            fontSize: 16,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
