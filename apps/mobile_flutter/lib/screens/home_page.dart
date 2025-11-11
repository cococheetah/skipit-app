import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../models/queue_item.dart';
import '../services/customer_actions_service.dart';
import '../services/customer_queue_service.dart';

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

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        _HeroCard(),
        SizedBox(height: 16),
        _CurrentQueuesSection(), // 🔹 lives only on Home
      ],
    );
  }
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  final _customerActions = CustomerActions();

  // all queues from Firestore
  final List<QueueItem> _allQueues = [];

  // queue IDs this user is currently in (waiting/called)
  final Set<String> _joinedIds = {};

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _queuesSub;
  StreamSubscription<QuerySnapshot>? _membershipSub;

  bool _loadingQueues = true;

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

    // seed with whatever was passed in (treat as queueIds)
    _joinedIds.addAll(widget.queues);

    _listenToQueues();
    _listenToJoinedQueues();
  }

  @override
  void dispose() {
    _queuesSub?.cancel();
    _membershipSub?.cancel();
    _controller.dispose();
    super.dispose();
  }

  // listen to skipit-queues for live queue data
  void _listenToQueues() {
    _queuesSub = FirebaseFirestore.instance
        .collection('skipit-queues')
        .orderBy('name')
        .snapshots()
        .listen((snapshot) {
      final items = snapshot.docs.map(_queueFromDoc).toList();
      if (!mounted) return;
      setState(() {
        _allQueues
          ..clear()
          ..addAll(items);
        _loadingQueues = false;
      });
    }, onError: (e) {
      // if this breaks, we at least stop the spinner
      if (!mounted) return;
      _loadingQueues = false;
    });
  }

  // listen to membership for this user
  void _listenToJoinedQueues() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final uid = user.uid;

    _membershipSub = FirebaseFirestore.instance
        .collectionGroup('members')
        .where('userId', isEqualTo: uid)
        .snapshots()
        .listen((snapshot) {
      final ids = <String>{};
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final status = data['status'];
        if (status == 'waiting' || status == 'called') {
          final queueRef = doc.reference.parent.parent;
          if (queueRef != null) {
            ids.add(queueRef.id);
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _joinedIds
          ..clear()
          ..addAll(ids);
      });
    }, onError: (e) {
      // if the query fails, keep whatever we had
    });
  }

  // map Firestore doc -> QueueItem used by UI
  QueueItem _queueFromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();

    final waitingCount = (data['waitingCount'] ?? 0) as int;
    final avgRaw =
        (data['avgServiceRatePerMin'] ?? data['averageServiceSeconds']);

    final String waitTime = _formatWaitTime(waitingCount, avgRaw);

    return QueueItem(
      id: doc.id,
      name: (data['name'] ?? 'Unnamed') as String,
      category: (data['category'] ?? 'Queue') as String,
      waitTime: waitTime,
      imageUrl: (data['imageUrl'] ??
              'https://images.unsplash.com/photo-1529070538774-1843cb3265df?auto=format&fit=crop&w=800')
          as String,
      rating: (data['rating'] is int || data['rating'] is double)
          ? (data['rating'] as num).toDouble()
          : 4.5,
      location: (data['location'] ?? '') as String,
      isPopular: (data['isPopular'] ?? false) as bool,
      description: (data['description'] ?? '') as String,
      isFavorite: false,
      currentQueueSize: waitingCount,
      isOpen: ((data['status'] ?? 'open') == 'open') &&
          ((data['isOpen'] ?? true) == true),
    );
  }

  // simple ETA label from waitingCount + avg service
  String _formatWaitTime(int waitingCount, Object? avg) {
    if (waitingCount <= 0) return 'No wait';
    if (avg is num && avg > 0) {
      double minutesPerPerson;
      if (avg > 20) {
        // assume seconds per person
        minutesPerPerson = avg / 60.0;
      } else {
        // assume customers served per minute
        minutesPerPerson = 1.0 / avg;
      }
      final est = (waitingCount * minutesPerPerson).ceil();
      if (est <= 1) return '~1 min';
      if (est <= 5) return '1–5 min';
      if (est <= 15) return '5–15 min';
      if (est <= 30) return '15–30 min';
      return '$est+ min';
    }
    return '—';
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

  @override
  Widget build(BuildContext context) {
    final fbUser = FirebaseAuth.instance.currentUser;
    final effectiveName =
        (fbUser?.displayName != null && fbUser!.displayName!.isNotEmpty)
            ? fbUser.displayName!
            : (widget.userName.isNotEmpty
                ? widget.userName
                : _nameFromEmail(fbUser?.email));

    // queues the user is currently in
    final joinedItems =
        _allQueues.where((q) => _joinedIds.contains(q.id)).toList();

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

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Current Queues (${joinedItems.length})',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF2D3142),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (_loadingQueues)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (joinedItems.isEmpty)
                  _buildEmptyState()
                else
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
                      final item = joinedItems[index];
                      return TweenAnimationBuilder<double>(
                        duration:
                            Duration(milliseconds: 400 + (index * 100)),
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
                        child: _buildQueueCard(item, index),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQueueCard(QueueItem item, int index) {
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
        onTap: () => _showQueueActions(item),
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
                          await CustomerQueueService().leaveQueue(item.id);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('You left the queue.')),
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
                              SnackBar(content: Text('Unexpected error: $e')),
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
                      child: _PlacePickerSheet(items: _allQueues),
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

                      // place picker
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

                            final size =
                                int.tryParse(partyCtrl.text.trim());

                            try {
                              await _customerActions
                                  .joinQueue(selected!.id);

                              if (mounted) {
                                setState(() {
                                  _joinedIds.add(selected!.id);
                                });
                              }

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

  void _showQueueActions(QueueItem item) {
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
                      await _customerActions.leaveQueue(item.id);

                      if (mounted) {
                        setState(() {
                          _joinedIds.remove(item.id);
                        });
                      }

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
  const _PlacePickerSheet({required this.items});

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

    final favorites = filtered.where((q) => q.isPopular).toList();
    final others = filtered.where((q) => !q.isPopular).toList();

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
        trailing: q.isPopular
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

class _CurrentQueuesSection extends StatelessWidget {
  const _CurrentQueuesSection();

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();

    final firestore = FirebaseFirestore.instance;

    final stream = firestore
        .collectionGroup('members')
        .where('userId', isEqualTo: uid)
        .where('status', whereIn: ['waiting', 'called', 'left'])
        .snapshots();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const SizedBox(height: 80, child: Center(child: CircularProgressIndicator()));
        }
        if (!snap.hasData || snap.data!.docs.isEmpty) {
          return const Text("Current Queues (0)");
        }

        final docs = snap.data!.docs;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Current Queues (${docs.length})", style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...docs.map((m) => _QueueCardFromMemberDoc(memberDoc: m)),
          ],
        );
      },
    );
  }
}

class _QueueCardFromMemberDoc extends StatelessWidget {
  const _QueueCardFromMemberDoc({required this.memberDoc});
  final QueryDocumentSnapshot<Map<String, dynamic>> memberDoc;

  @override
  Widget build(BuildContext context) {
    final data = memberDoc.data();
    final status = (data['status'] as String?) ?? 'waiting';
    // extract queueId from path skipit-queues/{queueId}/members/{uid}
    final segments = memberDoc.reference.path.split('/');
    final queueId = segments.length >= 2 ? segments[1] : 'unknown';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: const Icon(Icons.restaurant),
        title: Text(data['queueName'] ?? 'Cafe'), // optional: denormalize name on join
        subtitle: Text('Status: $status'),
        trailing: PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'leave') {
              try {
                await CustomerQueueService().leaveQueue(queueId);
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('Left queue')));
                }
              } on FirebaseFunctionsException catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to leave: ${e.code} ${e.message ?? ''}')),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text('Failed to leave: $e')));
                }
              }
            }
          },
          itemBuilder: (c) => const [
            PopupMenuItem(value: 'leave', child: Text('Leave queue')),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard();
  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.schedule),
        title: const Text('Welcome!'),
        subtitle: const Text('Join queues and track your wait times in real time.'),
        trailing: IconButton(icon: const Icon(Icons.alarm), onPressed: () {}),
      ),
    );
  }
}