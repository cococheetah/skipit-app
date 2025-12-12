import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../models/queue_item.dart';
import '../services/favorites_service.dart';
import '../services/customer_actions_service.dart';
import '../utils/queue_mapper.dart';

// main customer home screen showing current queues and the add queue entry point
class HomePage extends StatefulWidget {
  final String userName;
  final List<String> queues; // initial known queues (ids or names)

  const HomePage({
    super.key,
    required this.userName,
    required this.queues,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  // customer side actions that hit Cloud Functions for join/leave etc
  final _customerActions = CustomerActions();
  final _favoritesService = FavoritesService.instance;

  // all queues from Firestore (for the place picker bottom sheet)
  final List<QueueItem> _allQueues = [];
  Set<String> _favoriteIds = {};

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _queuesSub;
  StreamSubscription<Set<String>>? _favoritesSub;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );
    _controller.forward();

    _listenToQueues(); // 🔹 live skipit-queues for the place picker
    _listenToFavorites();
  }

  @override
  void dispose() {
    _queuesSub?.cancel();
    _favoritesSub?.cancel();
    _controller.dispose();
    super.dispose();
  }

  // listen to skipit-queues for live queue data that powers the Add Queue sheet
  void _listenToQueues() {
    _queuesSub = FirebaseFirestore.instance
        .collection('skipit-queues')
        .orderBy('name')
        .snapshots()
        .listen((snapshot) {
      final items = snapshot.docs.map(queueItemFromDoc).toList();
      if (!mounted) return;
      setState(() {
        _allQueues
          ..clear()
          ..addAll(items);
      });
    }, onError: (e) {
      // if this breaks, we at least stop the spinner
      debugPrint('Error loading queues: $e');
    });
  }

  void _listenToFavorites() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return; // no favorites until signed in

    // keep a local set in sync so we can mark cards as favorited
    _favoritesSub = _favoritesService.favoriteIdsStream().listen((ids) {
      if (!mounted) return;
      setState(() {
        _favoriteIds = ids;
      });
    }, onError: (e) {
      debugPrint('Error loading favorites: $e');
    });
  }

  String _nameFromEmail(String? email) {
    if (email == null || !email.contains('@')) return 'Guest';
    return email.split('@').first;
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  Future<List<_JoinedMembership>> _loadJoinedMemberships(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    final firestore = FirebaseFirestore.instance;

    String _queueIdFromData(Map<String, dynamic> data, String fallback) {
      final raw = data['queueId'];
      if (raw is String && raw.trim().isNotEmpty) return raw.trim();
      if (raw != null && raw.toString().trim().isNotEmpty) {
        return raw.toString().trim();
      }
      return fallback;
    }

    final futures = docs.map((d) async {
      try {
        final data = d.data();
        final queueId = _queueIdFromData(data, d.id);

        final qSnap =
            await firestore.collection('skipit-queues').doc(queueId).get();
        if (!qSnap.exists) return null;

        final item = queueItemFromDoc(qSnap);
        return _JoinedMembership(
          item: item,
          queueId: queueId,
          membershipDocId: d.id,
        );
      } catch (e) {
        debugPrint('Failed to load membership doc ${d.id}: $e');
        return null;
      }
    }).toList();

    final results = await Future.wait(futures);
    final joined = results.whereType<_JoinedMembership>().toList()
      ..sort((a, b) => a.item.name.compareTo(b.item.name));

    return joined;
  }

  @override
  Widget build(BuildContext context) {
    final fbUser = FirebaseAuth.instance.currentUser;
    final effectiveName = () {
      final display = fbUser?.displayName ?? '';
      if (display.isNotEmpty) return display;

      final fromEmail = _nameFromEmail(fbUser?.email);
      if (fromEmail != 'Guest') return fromEmail;

      if (widget.userName.isNotEmpty) return widget.userName;
      return 'Guest';
    }();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const SizedBox.shrink(),
        title: const Text(
          'Home',
          style: TextStyle(
            color: Color(0xFF2D3142),
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Container(
              width: 32,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0C3C82).withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: FloatingActionButton.extended(
          onPressed: () => _openAddQueueSheet(context),
          icon: const Icon(Icons.add_rounded, size: 24),
          label: const Text(
            'Add Queue',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          backgroundColor: const Color(0xFF0C3C82),
          foregroundColor: Colors.white,
          elevation: 0,
          extendedPadding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
      ),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // greeting
                Text(
                  'Hi $effectiveName!',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2D3142),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _getGreeting(),
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 20),

                // hero card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF0C3C82).withOpacity(0.2),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 15,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Welcome!',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0C3C82),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Join queues and track your wait times in real time.',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[600],
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0C3C82).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.access_time_rounded,
                          color: Color(0xFF0C3C82),
                          size: 40,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Current queues section using /users/{uid}/memberships + live queue data
                if (fbUser == null)
                  _buildEmptyState()
                else
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(fbUser.uid)
                        .collection('memberships')
                        .where('status', whereIn: ['waiting', 'called'])
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'Error loading memberships: ${snapshot.error}',
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        );
                      }

                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 40),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }

                      final docs = snapshot.data?.docs ?? [];

                      // 🔹 If Firestore truly has zero docs, show 0 state
                      if (docs.isEmpty) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Current Queues (0)',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF2D3142),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildEmptyState(),
                          ],
                        );
                      }

                      final debugQueueIds = docs
                          .map((d) {
                            final data = d.data();
                            final raw = data['queueId'];
                            if (raw is String && raw.trim().isNotEmpty) {
                              return raw.trim();
                            }
                            if (raw != null &&
                                raw.toString().trim().isNotEmpty) {
                              return raw.toString().trim();
                            }
                            return d.id;
                          })
                          .join(', ');

                      return FutureBuilder<List<_JoinedMembership>>(
                        future: _loadJoinedMemberships(docs),
                        builder: (context, joinedSnap) {
                          if (joinedSnap.hasError) {
                            return Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                'Error loading queues: ${joinedSnap.error}',
                                style: const TextStyle(color: Colors.redAccent),
                              ),
                            );
                          }

                          if (joinedSnap.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 40),
                                child: CircularProgressIndicator(),
                              ),
                            );
                          }

                          final joinedItems =
                              joinedSnap.data ?? const <_JoinedMembership>[];

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Current Queues (${joinedItems.length})',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF2D3142),
                                ),
                              ),
                              const SizedBox(height: 16),

                              if (joinedItems.isEmpty) ...[
                                // show what Firestore returned vs what UI matched
                                Text(
                                  'Firestore memberships found: ${docs.length}\n'
                                  'Queue IDs from Firestore: $debugQueueIds\n'
                                  'But none matched skipit-queues documents',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ] else
                                GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    childAspectRatio: 0.85,
                                    crossAxisSpacing: 16,
                                    mainAxisSpacing: 16,
                                  ),
                                  itemCount: joinedItems.length,
                                  itemBuilder: (context, index) {
                                    final joined = joinedItems[index];
                                    return TweenAnimationBuilder<double>(
                                      duration: Duration(
                                          milliseconds: 400 + (index * 100)),
                                      tween: Tween(begin: 0.0, end: 1.0),
                                      curve: Curves.easeOutBack,
                                      builder: (context, value, child) {
                                        return Transform.scale(
                                          scale: value,
                                          child: Opacity(
                                            opacity: value,
                                            child: child,
                                          ),
                                        );
                                      },
                                      child: _buildQueueCard(joined, index),
                                    );
                                  },
                                ),
                            ],
                          );
                        },
                      );
                    },
                  )

              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQueueCard(_JoinedMembership joined, int index) {
    final item = joined.item;
    final isFeatured = index == 0;
    final cardColor = isFeatured ? const Color(0xFF0C3C82) : Colors.white;
    final textColor = isFeatured ? Colors.white : const Color(0xFF2D3142);
    final subtitleColor = isFeatured ? Colors.white70 : Colors.grey[600];
    final iconBgColor = isFeatured
        ? Colors.white.withOpacity(0.2)
        : const Color(0xFF0C3C82).withOpacity(0.1);
    final iconColor = isFeatured ? Colors.white : const Color(0xFF0C3C82);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showQueueActions(joined),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isFeatured
                  ? const Color(0xFF0C3C82).withOpacity(0.3)
                  : Colors.grey.withOpacity(0.15),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isFeatured
                    ? const Color(0xFF0C3C82).withOpacity(0.2)
                    : Colors.black.withOpacity(0.04),
                blurRadius: 15,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // top row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: iconBgColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _categoryIcon(item.category),
                      color: iconColor,
                      size: 22,
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: isFeatured ? Colors.white : Colors.grey[400],
                      size: 20,
                    ),
                    onSelected: (value) async {
                      if (value == 'leave') {
                        try {
                          await _customerActions.leaveQueue(
                            joined.queueId,
                            membershipDocId: joined.membershipDocId,
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('You left the queue.')),
                            );
                          }
                        } on FirebaseFunctionsException catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Failed to leave queue: ${e.code} ${e.message ?? ''}',
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content:
                                      Text('Unexpected error: $e')),
                            );
                          }
                        }
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem<String>(
                        value: 'leave',
                        child: Text('Leave queue'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // image
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Image.network(
                          item.imageUrl,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.45),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 14,
                                color: Color(0xFFFFD166),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                item.rating.toStringAsFixed(1),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: (item.isOpen ? Colors.green : Colors.red)
                                .withOpacity(0.85),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.isOpen ? 'Open' : 'Closed',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const Spacer(),

              Text(
                item.name,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),

              Text(
                '${item.category} • ${item.location}',
                style: TextStyle(
                  fontSize: 12,
                  color: subtitleColor,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),

              Row(
                children: [
                  const Icon(Icons.access_time_rounded, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    item.waitTime,
                    style: TextStyle(
                      fontSize: 12,
                      color: subtitleColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${(item.currentQueueSize ?? 0).clamp(0, 999)} in line',
                    style: TextStyle(
                      fontSize: 11,
                      color: subtitleColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ((item.currentQueueSize ?? 0) / 20).clamp(0.0, 1.0),
                  backgroundColor: isFeatured
                      ? Colors.white.withOpacity(0.3)
                      : Colors.grey[200],
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isFeatured ? Colors.white : const Color(0xFF0C3C82),
                  ),
                  minHeight: 6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _categoryIcon(String category) {
    final c = category.toLowerCase();
    if (c.contains('coffee')) return Icons.coffee_rounded;
    if (c.contains('pizza')) return Icons.local_pizza_rounded;
    if (c.contains('restaurant') || c.contains('cafe')) {
      return Icons.restaurant_rounded;
    }
    if (c.contains('gym')) return Icons.fitness_center_rounded;
    if (c.contains('office')) return Icons.school_rounded;
    if (c.contains('smoothie')) return Icons.local_drink_rounded;
    return Icons.place_rounded;
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: Colors.grey[100],
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.inbox_outlined,
                size: 50,
                color: Colors.grey[400],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No queues yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap the button below to\njoin your first queue',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[500],
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==== Add Queue Sheet ====

  void _openAddQueueSheet(BuildContext context) {
    final partyCtrl = TextEditingController();
    QueueItem? selected;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: StatefulBuilder(
              builder: (context, setLocal) {
                Future<void> pickPlace() async {
                  final result = await showModalBottomSheet<QueueItem>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      child: _PlacePickerSheet(
                        items: _allQueues,
                        favoriteIds: _favoriteIds,
                      ),
                    ),
                  );
                  if (result != null) setLocal(() => selected = result);
                }

                return SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 20),
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const Text(
                        'Add Queue',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF2D3142),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // place picker (uses skipit-queues via _allQueues)
                      InkWell(
                        onTap: pickPlace,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF5F7FA),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: selected != null
                                  ? const Color(0xFF0C3C82)
                                  : Colors.grey.shade300,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFF0C3C82).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.place_outlined,
                                  color: Color(0xFF0C3C82),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      selected?.name ?? 'Choose a place',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                        color: selected == null
                                            ? Colors.grey[600]
                                            : const Color(0xFF2D3142),
                                      ),
                                    ),
                                    if (selected != null) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        '${selected!.category} • ${selected!.location}',
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.star_rounded,
                                            size: 14,
                                            color: Color(0xFFFF6B35),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            selected!.rating.toStringAsFixed(1),
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF2D3142),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          const Icon(
                                            Icons.access_time_rounded,
                                            size: 14,
                                            color: Color(0xFF0C3C82),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            selected!.waitTime,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF2D3142),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Colors.grey[600],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // party size
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F7FA),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.grey.shade300,
                            width: 1.5,
                          ),
                        ),
                        child: TextField(
                          controller: partyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Number of guest(s)',
                            labelStyle: TextStyle(
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w600,
                            ),
                            prefixIcon: Icon(
                              Icons.groups_rounded,
                              color: Colors.grey[600],
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 16,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0C3C82),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () async {
                            if (selected == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content:
                                      const Text('Please choose a place.'),
                                  backgroundColor: const Color(0xFF0C3C82),
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              );
                              return;
                            }

                            final size = int.tryParse(partyCtrl.text.trim());

                            try {
                              await _customerActions
                                  .joinQueue(selected!.id, partySize: size);

                              Navigator.of(sheetContext).pop();

                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Queued at ${selected!.name}'
                                    '${size != null ? ' • $size people' : ''}'
                                    ' • Wait: ${selected!.waitTime}',
                                  ),
                                  backgroundColor: const Color(0xFF0C3C82),
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              );
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content:
                                      Text('Failed to join queue: $e'),
                                  backgroundColor: Colors.redAccent,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              );
                            }
                          },
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Icon(Icons.add_rounded, size: 24),
                              SizedBox(width: 8),
                              Text(
                                'Add Queue',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _showQueueActions(_JoinedMembership joined) {
    final item = joined.item;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                item.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2D3142),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'You are currently in this queue.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.logout_rounded, size: 20),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    try {
                      await _customerActions.leaveQueue(
                        joined.queueId,
                        membershipDocId: joined.membershipDocId,
                      );

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Left queue at ${item.name}'),
                          backgroundColor: Colors.redAccent,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Failed to leave queue: $e'),
                          backgroundColor: Colors.redAccent,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      );
                    }
                  },
                  label: const Text(
                    'Leave queue',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlacePickerSheet extends StatefulWidget {
  final List<QueueItem> items;
  final Set<String> favoriteIds;
  const _PlacePickerSheet({
    required this.items,
    required this.favoriteIds,
  });

  @override
  State<_PlacePickerSheet> createState() => _PlacePickerSheetState();
}

class _PlacePickerSheetState extends State<_PlacePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.items
        .where((q) =>
            q.name.toLowerCase().contains(_query.toLowerCase().trim()))
        .toList();

    final favorites =
        filtered.where((q) => widget.favoriteIds.contains(q.id)).toList();
    final others = filtered.where((q) => !widget.favoriteIds.contains(q.id)).toList();

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF5F7FA),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.grey.shade300,
                  width: 1.5,
                ),
              ),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search places',
                  hintStyle: TextStyle(color: Colors.grey[500]),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: Colors.grey[600],
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (favorites.isNotEmpty) ...[
                    Padding(
                      padding:
                          const EdgeInsets.fromLTRB(8, 12, 8, 12),
                      child: Row(
                        children: const [
                          Icon(
                            Icons.star_rounded,
                            color: Color(0xFFFF6B35),
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Favorites',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: Color(0xFF2D3142),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...favorites.map(_tile),
                    const SizedBox(height: 8),
                  ],
                  Padding(
                    padding:
                        const EdgeInsets.fromLTRB(8, 12, 8, 12),
                    child: Row(
                      children: const [
                        Icon(
                          Icons.explore_outlined,
                          color: Color(0xFF0C3C82),
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Explore',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: Color(0xFF2D3142),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...others.map(_tile),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(QueueItem q) {
    final isFavorite = widget.favoriteIds.contains(q.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: const Color(0xFFF5F7FA),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            image: DecorationImage(
              image: NetworkImage(q.imageUrl),
              fit: BoxFit.cover,
            ),
          ),
        ),
        title: Text(
          q.name,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: Color(0xFF2D3142),
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '${q.category} • ${q.location} • ${q.waitTime}',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        trailing: isFavorite
            ? const Icon(
                Icons.star_rounded,
                color: Color(0xFFFF6B35),
                size: 24,
              )
            : null,
        onTap: () => Navigator.of(context).pop(q),
      ),
    );
  }
}

class _JoinedMembership {
  const _JoinedMembership({
    required this.item,
    required this.queueId,
    required this.membershipDocId,
  });

  final QueueItem item;
  final String queueId;
  final String membershipDocId;
}
