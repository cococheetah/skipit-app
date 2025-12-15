import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/auth_service.dart';
import '../services/business_actions_service.dart';
import '../services/user_service.dart';

// business side home screen where they manage a single queue
class BusinessHomePage extends StatefulWidget {
  const BusinessHomePage({super.key});

  @override
  State<BusinessHomePage> createState() => _BusinessHomePageState();
}

class _BusinessHomePageState extends State<BusinessHomePage> {
  // entry point for business actions that hit Cloud Functions or Firestore
  final _businessActions = BusinessActions();
  bool _serving = false;
  bool _autoEstimate = true;
  bool _updatingStatus = false;
  double? _manualMinutesConfirmed;
  final TextEditingController _manualAverageController =
      TextEditingController();

  // serve whoever is currently first in line
  Future<void> _serveNext(String queueId) async {
    if (_serving) return;
    setState(() => _serving = true);
    try {
      int? partySize;
      try {
        final snap = await FirebaseFirestore.instance
            .collection('skipit-queues')
            .doc(queueId)
            .collection('members')
            .where('status', isEqualTo: 'waiting')
            .orderBy('joinedAt')
            .limit(1)
            .get();
        if (snap.docs.isNotEmpty) {
          final ps = snap.docs.first.data()['partySize'];
          if (ps is num) partySize = ps.toInt();
        }
      } catch (_) {}

      final served = await _businessActions.serveNext(queueId);
      if (!mounted) return;
      final partyMsg =
          (partySize != null && served > 0) ? 'party of $partySize' : null;
      final label = partyMsg ?? '$served customer(s)';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Served $label.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to dequeue: $e')),
      );
    } finally {
      if (mounted) setState(() => _serving = false);
    }
  }

  // serve a specific member if we already know their id
  Future<void> _serveSpecific(
    String queueId,
    String memberId, {
    int? partySize,
  }) async {
    if (_serving) return;
    setState(() => _serving = true);
    try {
      final ok = await _businessActions.serveMember(queueId, memberId);
      if (!mounted) return;
      final msg = ok
          ? 'Removed ${partySize != null ? 'party of $partySize' : 'customer'} from queue.'
          : 'Nothing to serve.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to dequeue: $e')),
      );
    } finally {
      if (mounted) setState(() => _serving = false);
    }
  }

  @override
  void dispose() {
    _manualAverageController.dispose();
    super.dispose();
  }

  Future<void> _setStatus(String queueId, String status) async {
    if (_updatingStatus) return;
    setState(() => _updatingStatus = true);
    try {
      await _businessActions.updateStatus(queueId, status);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Queue status set to ${status.toUpperCase()}.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update status: $e')),
      );
    } finally {
      if (mounted) setState(() => _updatingStatus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // if business is not logged in anymore, send them back to login
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.go('/login');
      });
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Business Home'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.go('/business-settings'),
            icon: const Icon(Icons.settings),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              await AuthService().signOut();
              if (context.mounted) context.go('/login');
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      // first figure out which queue this business actually owns
      body: FutureBuilder<String?>(
        future: UserService.instance.fetchOwnedQueueId(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data == null) {
            return _EmptyState(
              message:
                  'No queue found for this account yet. Create one from the business signup flow.',
              onBack: () => context.go('/signup'),
            );
          }

          final queueId = snapshot.data!;

          // then watch that single queue document in real time
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('skipit-queues')
                .doc(queueId)
                .snapshots(),
            builder: (context, queueSnap) {
              if (queueSnap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (!queueSnap.hasData || !queueSnap.data!.exists) {
                return _EmptyState(
                  message:
                      'We could not load your queue. It may have been deleted.',
                  onBack: () => context.go('/signup'),
                );
              }

              final data = queueSnap.data!.data() ?? {};
              final name = (data['name'] ?? 'Your Queue').toString();
              final category = (data['category'] ?? 'Business').toString();
              final waiting = (data['waitingCount'] ?? 0) is num
                  ? (data['waitingCount'] as num).toInt()
                  : 0;
              final status = (data['status'] ?? 'open').toString();
              final averageWaitSeconds = data['averageWaitSeconds'] is num
                  ? (data['averageWaitSeconds'] as num).toDouble()
                  : null;
              final averageServiceSeconds = data['averageServiceSeconds'] is num
                  ? (data['averageServiceSeconds'] as num).toDouble()
                  : 300;
              final waitSamples = data['waitSamples'] is num
                  ? (data['waitSamples'] as num).toInt()
                  : 0;
              final location = (data['location'] ?? '').toString();

              // manual input with the latest observed average if the user has not typed anything yet
              if (_manualAverageController.text.isEmpty &&
                  (averageWaitSeconds ?? averageServiceSeconds) > 0) {
                final seedMinutes =
                    ((averageWaitSeconds ?? averageServiceSeconds) / 60)
                        .clamp(0, 999)
                        .toDouble()
                        .toStringAsFixed(1);
                _manualAverageController.text = seedMinutes;
                _manualMinutesConfirmed ??=
                    double.tryParse(seedMinutes) ?? _manualMinutesConfirmed;
              }
              final manualConfirmedMinutes =
                  _autoEstimate ? null : _manualMinutesConfirmed;
              final effectiveAvgSeconds = _autoEstimate
                  ? (averageWaitSeconds ?? averageServiceSeconds)
                  : ((manualConfirmedMinutes != null &&
                          manualConfirmedMinutes > 0)
                      ? manualConfirmedMinutes * 60
                      : (averageWaitSeconds ?? averageServiceSeconds));
              final averagePerParty = (effectiveAvgSeconds > 0)
                  ? Duration(seconds: effectiveAvgSeconds.round())
                  : null;

              return Padding(
                padding: const EdgeInsets.all(20),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: status == 'open'
                                        ? Colors.green.withOpacity(0.12)
                                        : status == 'preparing'
                                            ? Colors.orange.withOpacity(0.12)
                                            : Colors.red.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    status.toUpperCase(),
                                    style: TextStyle(
                                      color: status == 'open'
                                          ? Colors.green.shade700
                                          : status == 'preparing'
                                              ? Colors.orange.shade700
                                              : Colors.red.shade700,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.place_outlined,
                                  size: 20, color: Colors.grey),
                              const SizedBox(width: 6),
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 200),
                                child: Text(
                                  location.isNotEmpty
                                      ? location
                                      : 'No location set',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: location.isNotEmpty
                                        ? Colors.black
                                        : Colors.grey[600],
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            label: Text(
                              _updatingStatus
                                  ? 'Updating...'
                                  : 'Open',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            avatar: const Icon(Icons.check_circle, color: Colors.green),
                            onPressed: _updatingStatus || status == 'open'
                                ? null
                                : () => _setStatus(queueId, 'open'),
                          ),
                          ActionChip(
                            label: Text(
                              _updatingStatus ? 'Updating...' : 'Preparing',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            avatar: const Icon(Icons.schedule_rounded,
                                color: Colors.orange),
                            onPressed: _updatingStatus || status == 'preparing'
                                ? null
                                : () => _setStatus(queueId, 'preparing'),
                          ),
                          ActionChip(
                            label: Text(
                              _updatingStatus ? 'Updating...' : 'Closed',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            avatar:
                                const Icon(Icons.stop_circle, color: Colors.red),
                            onPressed: _updatingStatus || status == 'closed'
                                ? null
                                : () => _setStatus(queueId, 'closed'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.blue.shade50,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(Icons.people_alt_rounded,
                                    color: Colors.blue, size: 30),
                              ),
                              const SizedBox(width: 14),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Current queue size',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$waiting waiting',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Icon(Icons.timer_rounded,
                                        color: Colors.green, size: 30),
                                  ),
                                  const SizedBox(width: 14),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Average wait time',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        averagePerParty != null
                                            ? _formatDuration(averagePerParty)
                                            : 'No wait data yet',
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _autoEstimate
                                            ? (waitSamples > 0
                                                ? 'Auto from $waitSamples served parties'
                                                : 'Auto fallback to your default service time')
                                            : 'Manual estimate in use',
                                        style: TextStyle(color: Colors.grey[700]),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Auto-calculate wait times'),
                              subtitle: const Text(
                                  'Use observed averages to estimate each party’s time left.'),
                              value: _autoEstimate,
                              onChanged: (val) {
                                setState(() => _autoEstimate = val);
                              },
                            ),
                            if (!_autoEstimate) ...[
                              const SizedBox(height: 8),
                              ValueListenableBuilder<TextEditingValue>(
                                valueListenable: _manualAverageController,
                                builder: (context, value, _) {
                                  final manualAvgMinutes =
                                      double.tryParse(value.text);
                                  final canSave = manualAvgMinutes != null &&
                                      manualAvgMinutes > 0 &&
                                      (_manualMinutesConfirmed == null ||
                                          (_manualMinutesConfirmed! -
                                                  manualAvgMinutes)
                                              .abs() >
                                              0.001);
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      TextField(
                                        controller: _manualAverageController,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                        decoration: const InputDecoration(
                                          labelText: 'Average wait per party (minutes)',
                                          helperText:
                                              'Used to project the remaining time for each party.',
                                          prefixIcon:
                                              Icon(Icons.edit_calendar_outlined),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: ElevatedButton.icon(
                                          onPressed: canSave
                                              ? () {
                                                  setState(() {
                                                    _manualMinutesConfirmed =
                                                        manualAvgMinutes;
                                                  });
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                          'Manual average saved at ${manualAvgMinutes!.toStringAsFixed(1)} minutes per party.'),
                                                    ),
                                                  );
                                                }
                                              : null,
                                          icon:
                                              const Icon(Icons.check_circle_outline),
                                          label: const Text('OK'),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ],
                              const SizedBox(height: 8),
                              Text(
                                averagePerParty != null
                                    ? 'Estimated wait = ${_formatDuration(averagePerParty)} × parties ahead.'
                                    : 'Set an average to unlock per-party estimates.',
                                style: TextStyle(
                                  color: Colors.grey[700],
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: _serving || waiting <= 0
                                ? null
                                : () => _serveNext(queueId),
                            icon: _serving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.playlist_remove_rounded),
                            label: const Text('Serve next'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Queue ID: $queueId',
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 420,
                        child: _WaitingList(
                          queueId: queueId,
                          serving: _serving,
                          averagePerParty: averagePerParty,
                          onServeMember: (memberId, partySize) => _serveSpecific(
                            queueId,
                            memberId,
                            partySize: partySize,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// list of everyone still waiting in this queue
class _WaitingList extends StatelessWidget {
  const _WaitingList({
    required this.queueId,
    required this.serving,
    required this.onServeMember,
    required this.averagePerParty,
  });

  final String queueId;
  final bool serving;
  final void Function(String memberId, int? partySize) onServeMember;
  final Duration? averagePerParty;

  @override
  Widget build(BuildContext context) {
    // only look at members who are still marked as waiting
    final query = FirebaseFirestore.instance
        .collection('skipit-queues')
        .doc(queueId)
        .collection('members')
        .where('status', isEqualTo: 'waiting')
        .orderBy('joinedAt', descending: false);

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: query.snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data?.docs ?? const [];
        if (docs.isEmpty) {
          return Center(
            child: Text(
              'No one waiting right now.',
              style: TextStyle(color: Colors.grey[700]),
            ),
          );
        }

        return StreamBuilder<DateTime>(
          stream: Stream<DateTime>.periodic(
            const Duration(seconds: 15),
            (_) => DateTime.now(),
          ),
          initialData: DateTime.now(),
          builder: (context, tick) {
            final now = tick.data ?? DateTime.now();
            return ListView.separated(
              itemCount: docs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final d = docs[i];
                final data = d.data();
                final partySize = (data['partySize'] is num)
                    ? (data['partySize'] as num).toInt()
                    : 1;
                final pos = (data['position'] is num)
                    ? (data['position'] as num).toInt()
                    : i + 1;
                DateTime? joinedAt;
                final joinedField = data['joinedAt'];
                if (joinedField is Timestamp) joinedAt = joinedField.toDate();
                final waited = joinedAt != null
                    ? (now.isAfter(joinedAt)
                        ? now.difference(joinedAt)
                        : joinedAt.difference(now))
                    : Duration.zero;
                Duration? remaining;
                if (averagePerParty != null) {
                  final ahead = (pos - 1).clamp(0, 9999);
                  remaining = averagePerParty! * ahead;
                  if (remaining.isNegative) remaining = Duration.zero;
                }
                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.blue.shade50,
                      child: Text(
                        '$pos',
                        style: const TextStyle(color: Colors.blue),
                      ),
                    ),
                    title: Text('Party of $partySize'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Member ID: ${d.id}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          remaining != null
                              ? 'About ${_formatDuration(remaining)} until turn • waited ${_formatDuration(waited)}'
                              : 'Waited ${_formatDuration(waited)}',
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                      ],
                    ),
                    trailing: TextButton(
                      onPressed:
                          serving ? null : () => onServeMember(d.id, partySize),
                      child: serving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Serve now'),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

String _formatDuration(Duration duration) {
  if (duration.inHours >= 1) {
    final mins = duration.inMinutes.remainder(60);
    return mins > 0 ? '${duration.inHours}h ${mins}m' : '${duration.inHours}h';
  }
  if (duration.inMinutes >= 1) {
    final secs = duration.inSeconds.remainder(60);
    return duration.inMinutes < 5 && secs > 0
        ? '${duration.inMinutes}m ${secs}s'
        : '${duration.inMinutes}m';
  }
  return '${duration.inSeconds}s';
}

// simple empty state when this business does not have a queue set up yet
class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message, required this.onBack});
  final String message;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.store_mall_directory_outlined,
                size: 64, color: Colors.grey),
            const SizedBox(height: 12),
            Text(
              message,
              style: TextStyle(color: Colors.grey[700]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onBack,
              child: const Text('Create Business'),
            ),
          ],
        ),
      ),
    );
  }
}