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
  // Brand colors – you could move these to a separate theme file later.
  static const Color _primaryBlue = Color(0xFF001551);
  static const Color _midBlue = Color(0xFF2E3C7D);
  static const Color _surface = Color(0xFFF5F7FB);
  static const Color _accentOrange = Color(0xFFFF8C42);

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
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Edit Name',
            style: TextStyle(
              color: _primaryBlue,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(color: _primaryBlue),
            decoration: const InputDecoration(
              hintText: 'Enter your name',
              hintStyle: TextStyle(color: Colors.black38),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: _midBlue),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: _primaryBlue),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.black54),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text(
                'Save',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _accentOrange,
                ),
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
      color: _surface,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Profile card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: _primaryBlue,
                  child: Icon(
                    Icons.person_rounded,
                    size: 40,
                    color: Colors.white,
                  ),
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
                          color: _primaryBlue,
                        ),
                      ),
                      Text(
                        email,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _editName,
                  icon: const Icon(Icons.edit, color: _midBlue),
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
            color: _accentOrange,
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
        text.toUpperCase(),
        style: const TextStyle(
          color: _midBlue,
          fontSize: 12,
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
    final isDestructive = color == _accentOrange;

    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: isDestructive ? _accentOrange : _primaryBlue,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isDestructive ? _accentOrange : _primaryBlue,
            fontSize: 16,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
