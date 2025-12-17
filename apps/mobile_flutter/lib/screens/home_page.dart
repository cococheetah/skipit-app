import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'dart:math' as math;

import '../models/queue_item.dart';
import '../services/favorites_service.dart';
import '../services/customer_actions_service.dart';
import '../utils/queue_mapper.dart';

// main customer home screen showing current queues and the add queue entry point
class HomePage extends StatefulWidget {
  final String userName;
  final List<String> queues;

  const HomePage({
    super.key,
    required this.userName,
    required this.queues,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}
 const Color kPrimaryBlue = Color(0xFF001551);
 const Color kMidBlue = Color(0xFF2E3C7D);
  const Color kAccentOrange = Color(0xFFFF8C42);
  const Color kSurface = Color(0xFFF5F7FB);

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  // Brand colors for SkipIt
  // static const Color kPrimaryBlue = Color(0xFF001551);
  // static const Color kMidBlue = Color(0xFF2E3C7D);
  // static const Color kAccentOrange = Color(0xFFFF8C42);
  // static const Color kSurface = Color(0xFFF5F7FB);
// ===== SkipIt Brand Colors (shared across widgets) =====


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

    _listenToQueues();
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
      debugPrint('Error loading queues: $e');
    });
  }

  void _listenToFavorites() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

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
        final position =
            (data['position'] is num) ? (data['position'] as num).toInt() : null;

        final qSnap =
            await firestore.collection('skipit-queues').doc(queueId).get();
        if (!qSnap.exists) return null;

        final qData = qSnap.data() ?? {};
        final item = queueItemFromDoc(qSnap);
        final waitingCount = (qData['waitingCount'] is num)
            ? (qData['waitingCount'] as num).toInt()
            : 0;
        final avgWaitSecondsRaw = qData['averageWaitSeconds'];
        final avgServiceSecondsRaw = qData['averageServiceSeconds'];
        final avgPerPartySeconds =
            avgWaitSecondsRaw is num && avgWaitSecondsRaw > 0
                ? avgWaitSecondsRaw.toDouble()
                : (avgServiceSecondsRaw is num && avgServiceSecondsRaw > 0
                    ? avgServiceSecondsRaw.toDouble()
                    : 300.0);

        final aheadCount =
            position != null ? math.max(0, position - 1) : null;
        final behindCount = position != null
            ? math.max(0, waitingCount - position)
            : null;
        final estSeconds =
            aheadCount != null ? aheadCount * avgPerPartySeconds : null;

        return _JoinedMembership(
          item: item,
          queueId: queueId,
          membershipDocId: d.id,
          position: position,
          aheadCount: aheadCount,
          behindCount: behindCount,
          estimatedWait: estSeconds != null
              ? Duration(seconds: estSeconds.round())
              : null,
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
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 360;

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
      backgroundColor: kSurface,
      appBar: AppBar(
        backgroundColor: kSurface,
        elevation: 0,
        leading: const SizedBox.shrink(),
        title: const Text(
          'Home',
          style: TextStyle(
            color: kPrimaryBlue,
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
              child: Center(
                child: SvgPicture.asset(
                  'assets/logo.svg',
                  height: 18,
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: kAccentOrange.withOpacity(0.4),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: FloatingActionButton.extended(
          onPressed: () => _openAddQueueSheet(context),
          icon: const Icon(Icons.add_rounded, size: 22),
          label: Text(
            'Add Queue',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: isSmallScreen ? 14 : 16,
            ),
          ),
          backgroundColor: kAccentOrange,
          foregroundColor: kPrimaryBlue,
          elevation: 0,
          extendedPadding: EdgeInsets.symmetric(
            horizontal: isSmallScreen ? 16 : 24,
            vertical: 12,
          ),
        ),
      ),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              isSmallScreen ? 12 : 16,
              10,
              isSmallScreen ? 12 : 16,
              100,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(effectiveName, isSmallScreen),
                SizedBox(height: isSmallScreen ? 18 : 22),

                // Hero card
                Container(
                  padding: EdgeInsets.all(isSmallScreen ? 14 : 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: kPrimaryBlue.withOpacity(0.15),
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
                            Text(
                              'Welcome!',
                              style: TextStyle(
                                fontSize: isSmallScreen ? 16 : 18,
                                fontWeight: FontWeight.w800,
                                color: kPrimaryBlue,
                              ),
                            ),
                            SizedBox(height: isSmallScreen ? 4 : 6),
                            Text(
                              'Join queues and track your wait times in real time.',
                              style: TextStyle(
                                fontSize: isSmallScreen ? 11 : 13,
                                color: Colors.grey[600],
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: isSmallScreen ? 60 : 80,
                        height: isSmallScreen ? 60 : 80,
                        decoration: BoxDecoration(
                          color: kPrimaryBlue.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          Icons.access_time_rounded,
                          color: kPrimaryBlue,
                          size: isSmallScreen ? 30 : 40,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: isSmallScreen ? 20 : 28),

                // Current queues section
                if (fbUser == null)
                  _buildEmptyState(isSmallScreen)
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

                      if (docs.isEmpty) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Current Queues (0)',
                              style: TextStyle(
                                fontSize: isSmallScreen ? 18 : 20,
                                fontWeight: FontWeight.w800,
                                color: kPrimaryBlue,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildEmptyState(isSmallScreen),
                          ],
                        );
                      }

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
                                style: TextStyle(
                                  fontSize: isSmallScreen ? 18 : 20,
                                  fontWeight: FontWeight.w800,
                                  color: kPrimaryBlue,
                                ),
                              ),
                              const SizedBox(height: 16),

                              if (joinedItems.isEmpty)
                                const Text(
                                  'No queues matched',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.redAccent,
                                  ),
                                )
                              else
                                GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: isSmallScreen ? 1 : 2,
                                    // Give cards extra vertical room to avoid
                                    // overflow on compact screens.
                                    childAspectRatio:
                                        isSmallScreen ? 0.95 : 0.62,
                                    crossAxisSpacing:
                                        isSmallScreen ? 12 : 16,
                                    mainAxisSpacing:
                                        isSmallScreen ? 12 : 16,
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
                                            opacity: value.clamp(0.0, 1.0),
                                            child: child,
                                          ),
                                        );
                                      },
                                      child: _buildQueueCard(
                                          joined, index, isSmallScreen),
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

  /// Branded header with gradient + logo + greeting
  Widget _buildHeader(String name, bool isSmallScreen) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        isSmallScreen ? 16 : 20,
        isSmallScreen ? 14 : 18,
        isSmallScreen ? 16 : 20,
        isSmallScreen ? 14 : 18,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kPrimaryBlue, kMidBlue],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          SvgPicture.asset(
            'assets/logo.svg',
            height: isSmallScreen ? 32 : 36,
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hi $name!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isSmallScreen ? 18 : 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _getGreeting(),
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: isSmallScreen ? 12 : 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQueueCard(
      _JoinedMembership joined, int index, bool isSmallScreen) {
    final item = joined.item;
    final etaLabel = joined.estimatedWait != null
        ? 'ETA ~${_formatDuration(joined.estimatedWait!)}'
        : item.waitTime;
    final aheadLabel = joined.aheadCount != null
        ? '${joined.aheadCount} ahead'
        : '${(item.currentQueueSize ?? 0).clamp(0, 999)} waiting';
    final behindLabel =
        joined.behindCount != null ? '${joined.behindCount} behind' : null;

    // Unified white card style with brand accents
    const cardColor = Colors.white;
    final textColor = kPrimaryBlue;
    final subtitleColor = Colors.grey[600];
    final iconBgColor = kPrimaryBlue.withOpacity(0.06);
    const iconColor = kPrimaryBlue;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showQueueActions(joined),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: EdgeInsets.all(isSmallScreen ? 12 : 14),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.grey.withOpacity(0.15),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 15,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: EdgeInsets.all(isSmallScreen ? 8 : 10),
                    decoration: BoxDecoration(
                      color: iconBgColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _categoryIcon(item.category),
                      color: iconColor,
                      size: isSmallScreen ? 18 : 22,
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: Colors.grey[400],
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
                                content: Text('You left the queue.'),
                              ),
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
                                    Text('Unexpected error: $e'),
                              ),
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
              SizedBox(height: isSmallScreen ? 8 : 10),

              // Image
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
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Colors.grey[300],
                              child: const Icon(Icons.image_not_supported),
                            );
                          },
                        ),
                      ),
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: isSmallScreen ? 6 : 8,
                            vertical: isSmallScreen ? 3 : 4,
                          ),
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
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: isSmallScreen ? 10 : 12,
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
                          padding: EdgeInsets.symmetric(
                            horizontal: isSmallScreen ? 6 : 8,
                            vertical: isSmallScreen ? 3 : 4,
                          ),
                          decoration: BoxDecoration(
                            color: (item.isOpen ? Colors.green : Colors.red)
                                .withOpacity(0.85),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.isOpen ? 'Open' : 'Closed',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: isSmallScreen ? 9 : 11,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

             SizedBox(height: isSmallScreen ? 6 : 8),


              Text(
                item.name,
                style: TextStyle(
                  fontSize: isSmallScreen ? 14 : 16,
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
                  fontSize: isSmallScreen ? 10 : 12,
                  color: subtitleColor,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: isSmallScreen ? 6 : 8),

              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.access_time_rounded,
                        size: isSmallScreen ? 12 : 14,
                        color: subtitleColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        etaLabel,
                        style: TextStyle(
                          fontSize: isSmallScreen ? 10 : 12,
                          color: subtitleColor,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.people_outline_rounded,
                        size: isSmallScreen ? 12 : 14,
                        color: subtitleColor,
                      ),
                      const SizedBox(width: 4),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isSmallScreen ? 160 : 200,
                        ),
                        child: Text(
                          behindLabel != null
                              ? '$aheadLabel • $behindLabel'
                              : aheadLabel,
                          style: TextStyle(
                            fontSize: isSmallScreen ? 9 : 11,
                            color: subtitleColor,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),

              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ((item.currentQueueSize ?? 0) / 20).clamp(0.0, 1.0),
                  backgroundColor: Colors.grey[200],
                  valueColor: const AlwaysStoppedAnimation<Color>(kPrimaryBlue),
                  minHeight: isSmallScreen ? 5 : 6,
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

  Widget _buildEmptyState(bool isSmallScreen) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: isSmallScreen ? 30 : 40),
        child: Column(
          children: [
            Container(
              width: isSmallScreen ? 80 : 100,
              height: isSmallScreen ? 80 : 100,
              decoration: BoxDecoration(
                color: kPrimaryBlue.withOpacity(0.06),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.inbox_outlined,
                size: isSmallScreen ? 40 : 50,
                color: kPrimaryBlue.withOpacity(0.6),
              ),
            ),
            SizedBox(height: isSmallScreen ? 16 : 20),
            Text(
              'No queues yet',
              style: TextStyle(
                fontSize: isSmallScreen ? 16 : 18,
                fontWeight: FontWeight.w700,
                color: kPrimaryBlue,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap the button below to\njoin your first queue',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: isSmallScreen ? 12 : 14,
                color: Colors.grey[600],
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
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

  // ==== Add Queue Sheet ====

  void _openAddQueueSheet(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 360;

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
              left: isSmallScreen ? 16 : 20,
              right: isSmallScreen ? 16 : 20,
              top: isSmallScreen ? 16 : 20,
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

                bool _isClosedOrPreparing(QueueItem? item) {
                  if (item == null) return false;
                  final s = item.status.trim().toLowerCase();
                  return s == 'closed' || s == 'preparing';
                }

                String _statusLabel(QueueItem? item) {
                  final raw = item?.status.trim();
                  if (raw == null || raw.isEmpty) return 'Open';
                  return raw[0].toUpperCase() + raw.substring(1);
                }

                Color _statusColor(QueueItem? item) {
                  final s = item?.status.trim().toLowerCase();
                  switch (s) {
                    case 'closed':
                      return Colors.redAccent;
                    case 'preparing':
                      return Colors.orange;
                    default:
                      return Colors.green;
                  }
                }

                final bool isClosedOrPreparing =
                    _isClosedOrPreparing(selected);

                return SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin:
                              EdgeInsets.only(bottom: isSmallScreen ? 16 : 20),
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Text(
                        'Add Queue',
                        style: TextStyle(
                          fontSize: isSmallScreen ? 20 : 24,
                          fontWeight: FontWeight.w800,
                          color: kPrimaryBlue,
                        ),
                      ),
                      SizedBox(height: isSmallScreen ? 16 : 20),

                      // Place picker
                      InkWell(
                        onTap: pickPlace,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding:
                              EdgeInsets.all(isSmallScreen ? 12 : 16),
                          decoration: BoxDecoration(
                            color: kSurface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: selected != null
                                  ? kPrimaryBlue
                                  : Colors.grey.shade300,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(
                                    isSmallScreen ? 10 : 12),
                                decoration: BoxDecoration(
                                  color: kPrimaryBlue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.place_outlined,
                                  color: kPrimaryBlue,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      selected?.name ?? 'Choose a place',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize:
                                            isSmallScreen ? 14 : 16,
                                        color: selected == null
                                            ? Colors.grey[600]
                                            : kPrimaryBlue,
                                      ),
                                    ),
                                    if (selected != null) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        '${selected!.category} • ${selected!.location}',
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: isSmallScreen
                                              ? 11
                                              : 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.star_rounded,
                                            size: isSmallScreen
                                                ? 12
                                                : 14,
                                            color: kAccentOrange,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            selected!.rating
                                                .toStringAsFixed(1),
                                            style: TextStyle(
                                              fontSize: isSmallScreen
                                                  ? 11
                                                  : 13,
                                              fontWeight:
                                                  FontWeight.w600,
                                              color: kPrimaryBlue,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          const Icon(
                                            Icons.access_time_rounded,
                                            size: 14,
                                            color: kPrimaryBlue,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            selected!.waitTime,
                                            style: TextStyle(
                                              fontSize: isSmallScreen
                                                  ? 11
                                                  : 13,
                                              fontWeight:
                                                  FontWeight.w600,
                                              color: kPrimaryBlue,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.circle,
                                            size: 10,
                                            color: _statusColor(selected),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _statusLabel(selected),
                                            style: TextStyle(
                                              color: _statusColor(selected),
                                              fontWeight: FontWeight.w700,
                                              fontSize: isSmallScreen
                                                  ? 11
                                                  : 13,
                                            ),
                                          ),
                                          if (_isClosedOrPreparing(selected))
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(left: 8),
                                              child: Text(
                                                'Not accepting queues right now',
                                                style: TextStyle(
                                                  color: Colors.redAccent,
                                                  fontSize: isSmallScreen
                                                      ? 11
                                                      : 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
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

                      // Party size
                      Container(
                        decoration: BoxDecoration(
                          color: kSurface,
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
                              fontSize:
                                  isSmallScreen ? 13 : 15,
                            ),
                            prefixIcon: Icon(
                              Icons.groups_rounded,
                              color: Colors.grey[600],
                              size: isSmallScreen ? 20 : 24,
                            ),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical:
                                  isSmallScreen ? 14 : 16,
                            ),
                          ),
                          style: TextStyle(
                              fontSize: isSmallScreen ? 14 : 16),
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: isSmallScreen ? 50 : 56,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kAccentOrange,
                            foregroundColor: kPrimaryBlue,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: isClosedOrPreparing
                              ? null
                              : () async {
                                  if (selected == null) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      SnackBar(
                                        content: const Text(
                                            'Please choose a place.'),
                                        backgroundColor: kPrimaryBlue,
                                        behavior:
                                            SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(
                                                  12),
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  final size =
                                      int.tryParse(partyCtrl.text.trim());

                                  try {
                                    await _customerActions
                                        .joinQueue(selected!.id, partySize: size);

                                    Navigator.of(sheetContext).pop();

                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Queued at ${selected!.name}'
                                          '${size != null ? ' • $size people' : ''}'
                                          ' • Wait: ${selected!.waitTime}',
                                        ),
                                        backgroundColor:
                                            kPrimaryBlue,
                                        behavior:
                                            SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(
                                                  12),
                                        ),
                                      ),
                                    );
                                  } catch (e) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            'Failed to join queue: $e'),
                                        backgroundColor:
                                            Colors.redAccent,
                                        behavior:
                                            SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(
                                                  12),
                                        ),
                                      ),
                                    );
                                  }
                                },
                          child: Row(
                            mainAxisAlignment:
                                MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                size: isSmallScreen ? 20 : 24,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Add Queue',
                                style: TextStyle(
                                  fontSize: isSmallScreen
                                      ? 16
                                      : 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (isClosedOrPreparing && selected != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            '${_statusLabel(selected)} businesses are not accepting queues. Please pick another place.',
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontSize: isSmallScreen ? 12 : 13,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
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
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 360;
    final item = joined.item;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.fromLTRB(
            isSmallScreen ? 16 : 20,
            isSmallScreen ? 12 : 16,
            isSmallScreen ? 16 : 20,
            isSmallScreen ? 20 : 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: EdgeInsets.only(
                      bottom: isSmallScreen ? 12 : 16),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius:
                        BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                item.name,
                style: TextStyle(
                  fontSize: isSmallScreen ? 16 : 18,
                  fontWeight: FontWeight.w800,
                  color: kPrimaryBlue,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'You are currently in this queue.',
                style: TextStyle(
                  fontSize: isSmallScreen ? 11 : 13,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: isSmallScreen ? 46 : 50,
                child: ElevatedButton.icon(
                  icon: Icon(
                    Icons.logout_rounded,
                    size: isSmallScreen ? 18 : 20,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    try {
                      await _customerActions.leaveQueue(
                        joined.queueId,
                        membershipDocId:
                            joined.membershipDocId,
                      );

                      ScaffoldMessenger.of(context)
                          .showSnackBar(
                        SnackBar(
                          content: Text(
                              'Left queue at ${item.name}'),
                          backgroundColor:
                              Colors.redAccent,
                          behavior:
                              SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(
                                    12),
                          ),
                        ),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(
                        SnackBar(
                          content: Text(
                              'Failed to leave queue: $e'),
                          backgroundColor:
                              Colors.redAccent,
                          behavior:
                              SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(
                                    12),
                          ),
                        ),
                      );
                    }
                  },
                  label: Text(
                    'Leave queue',
                    style: TextStyle(
                      fontSize:
                          isSmallScreen ? 14 : 16,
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
  State<_PlacePickerSheet> createState() =>
      _PlacePickerSheetState();
}

class _PlacePickerSheetState
    extends State<_PlacePickerSheet> {
  String _query = '';

  Color _statusColor(String status) {
    final s = status.trim().toLowerCase();
    if (s == 'closed') return Colors.redAccent;
    if (s == 'preparing') return Colors.orange;
    return Colors.green;
  }

  String _statusLabel(String status) {
    if (status.isEmpty) return 'Open';
    return status[0].toUpperCase() + status.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth =
        MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 360;

    final filtered = widget.items
        .where((q) =>
            q.name.toLowerCase().contains(
                  _query.toLowerCase().trim(),
                ))
        .toList();

    final favorites = filtered
        .where((q) => widget.favoriteIds.contains(q.id))
        .toList();
    final others = filtered
        .where((q) => !widget.favoriteIds.contains(q.id))
        .toList();

    return Padding(
      padding: EdgeInsets.only(
        left: isSmallScreen ? 16 : 20,
        right: isSmallScreen ? 16 : 20,
        top: isSmallScreen ? 16 : 20,
        bottom:
            MediaQuery.of(context).viewInsets.bottom +
                20,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: EdgeInsets.only(
                  bottom: isSmallScreen ? 16 : 20),
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius:
                    BorderRadius.circular(2),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: kSurface,
                borderRadius:
                    BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.grey.shade300,
                  width: 1.5,
                ),
              ),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search places',
                  hintStyle: TextStyle(
                    color: Colors.grey[500],
                    fontSize:
                        isSmallScreen ? 14 : 16,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: Colors.grey[600],
                    size: isSmallScreen ? 20 : 24,
                  ),
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical:
                        isSmallScreen ? 14 : 16,
                  ),
                ),
                style: TextStyle(
                    fontSize: isSmallScreen ? 14 : 16),
                onChanged: (v) =>
                    setState(() => _query = v),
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
                          const EdgeInsets.fromLTRB(
                              8, 12, 8, 12),
                      child: Row(
                        children: [
                          Icon(
                            Icons.star_rounded,
                            color: kAccentOrange,
                            size:
                                isSmallScreen ? 18 : 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Favorites',
                            style: TextStyle(
                              fontWeight:
                                  FontWeight.w800,
                              fontSize:
                                  isSmallScreen
                                      ? 14
                                      : 16,
                              color: kPrimaryBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...favorites.map(
                        (q) => _tile(q, isSmallScreen)),
                    const SizedBox(height: 8),
                  ],
                  Padding(
                    padding:
                        const EdgeInsets.fromLTRB(
                            8, 12, 8, 12),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.explore_outlined,
                          color: kPrimaryBlue,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Explore',
                          style: TextStyle(
                            fontWeight:
                                FontWeight.w800,
                            fontSize:
                                isSmallScreen
                                    ? 14
                                    : 16,
                            color: kPrimaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...others
                      .map((q) => _tile(q, isSmallScreen)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(QueueItem q, bool isSmallScreen) {
    final isFavorite =
        widget.favoriteIds.contains(q.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        borderRadius:
            BorderRadius.circular(16),
        color: kSurface,
      ),
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(
          horizontal: isSmallScreen ? 12 : 16,
          vertical: isSmallScreen ? 6 : 8,
        ),
        leading: Container(
          width: isSmallScreen ? 50 : 56,
          height: isSmallScreen ? 50 : 56,
          decoration: BoxDecoration(
            borderRadius:
                BorderRadius.circular(12),
            image: DecorationImage(
              image: NetworkImage(q.imageUrl),
              fit: BoxFit.cover,
            ),
          ),
        ),
        title: Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints:
                  BoxConstraints(maxWidth: isSmallScreen ? 140 : 170),
              child: Text(
                q.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: isSmallScreen ? 14 : 16,
                  color: kPrimaryBlue,
                ),
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _statusColor(q.status).withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _statusLabel(q.status),
                style: TextStyle(
                  fontSize: isSmallScreen ? 10 : 11.5,
                  fontWeight: FontWeight.w700,
                  color: _statusColor(q.status),
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '${q.category} • ${q.location} • ${q.waitTime}',
            style: TextStyle(
              fontSize: isSmallScreen ? 11 : 13,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        trailing: isFavorite
            ? Icon(
                Icons.star_rounded,
                color: kAccentOrange,
                size: isSmallScreen ? 18 : 20,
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
    this.position,
    this.aheadCount,
    this.behindCount,
    this.estimatedWait,
  });

  final QueueItem item;
  final String queueId;
  final String membershipDocId;
  final int? position;
  final int? aheadCount;
  final int? behindCount;
  final Duration? estimatedWait;
}
