import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/user_service.dart';
import '../services/auth_service.dart';

// settings page where a business can edit basic info
class BusinessSettingsPage extends StatefulWidget {
  const BusinessSettingsPage({super.key});

  @override
  State<BusinessSettingsPage> createState() => _BusinessSettingsPageState();
}

class _BusinessSettingsPageState extends State<BusinessSettingsPage> {
  final _nameCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _avgCtrl = TextEditingController();
  final _categories = const [
    'Restaurant',
    'Cafe',
    'Gym',
    'Retail',
    'Salon',
    'Other',
  ];

  String _category = 'Restaurant';
  bool _saving = false;
  bool _loaded = false;
  String? _queueId;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    _avgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadQueue() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Not signed in');
    final qid = await UserService.instance.fetchOwnedQueueId(user.uid);
    if (qid == null) throw StateError('Queue not found for this account');
    _queueId = qid;

    final doc = await FirebaseFirestore.instance
        .collection('skipit-queues')
        .doc(qid)
        .get();
    final data = doc.data() ?? {};

    if (!_loaded) {
      _nameCtrl.text = (data['name'] ?? '').toString();
      _locationCtrl.text = (data['location'] ?? '').toString();
      final avgSource = data['averageWaitSeconds'] ?? data['averageServiceSeconds'];
      final avgSeconds = avgSource is num ? avgSource.toDouble() : 0.0;
      if (avgSeconds > 0) {
        _avgCtrl.text = (avgSeconds / 60).toStringAsFixed(1);
      }
      final rawCat = (data['category'] ?? '').toString();
      if (rawCat.isNotEmpty) {
        _category = _categories.contains(rawCat) ? rawCat : rawCat;
      }
      _loaded = true;
    }
  }

  Future<void> _save() async {
    final queueId = _queueId;
    if (queueId == null) return;
    final user = FirebaseAuth.instance.currentUser;
    final name = _nameCtrl.text.trim();
    final location = _locationCtrl.text.trim();
    final avgMinutes = double.tryParse(_avgCtrl.text.trim());

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name is required.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final patch = <String, dynamic>{
        'name': name,
        'category': _category,
        'location': location,
      };
      if (avgMinutes != null && avgMinutes > 0) {
        final seconds = (avgMinutes * 60).round();
        patch['averageWaitSeconds'] = seconds;
        patch['averageServiceSeconds'] = seconds;
      }

      await FirebaseFirestore.instance
          .collection('skipit-queues')
          .doc(queueId)
          .set(patch, SetOptions(merge: true));

      if (user != null) {
        await user.updateDisplayName(name);
        await user.reload();
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set(
          {
            'businessName': name,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settings saved.')),
        );
        context.go('/business-home');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loadQueue(),
      builder: (context, snapshot) {
        final loading = snapshot.connectionState == ConnectionState.waiting;
        final error = snapshot.hasError;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Business Settings'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => context.go('/business-home'),
            ),
            actions: [
              IconButton(
                tooltip: 'Log out',
                icon: const Icon(Icons.logout),
                onPressed: () async {
                  await AuthService().signOut();
                  if (context.mounted) context.go('/login');
                },
              ),
            ],
          ),
          body: loading
              ? const Center(child: CircularProgressIndicator())
              : error
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Could not load settings: ${snapshot.error}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(16),
                      child: ListView(
                        children: [
                          TextField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Business name',
                              prefixIcon: Icon(Icons.storefront),
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _category,
                            items: _categories
                                .map((c) =>
                                    DropdownMenuItem(value: c, child: Text(c)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _category = v);
                            },
                            decoration: const InputDecoration(
                              labelText: 'Business type',
                              prefixIcon: Icon(Icons.category_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _locationCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Location',
                              hintText: 'Address or area',
                              prefixIcon: Icon(Icons.place_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _avgCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                    decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Average wait per party (minutes)',
                              prefixIcon: Icon(Icons.timer_outlined),
                            ),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: _saving ? null : _save,
                            icon: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined),
                            label: Text(_saving ? 'Saving...' : 'Save changes'),
                          ),
                        ],
                      ),
                    ),
        );
      },
    );
  }
}