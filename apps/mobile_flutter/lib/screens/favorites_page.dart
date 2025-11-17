import 'package:flutter/material.dart';
import '../data/mock_data.dart';
import '../models/favorite_queue_item.dart';
import '../services/favorites_service.dart';

import '../services/customer_actions_service.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../services/membership_service.dart';



class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  final Map<String, bool> _dismissedItems = {};
  final _favoritesService = FavoritesService.instance;

  // --- helpers reused from your original code ---

  int _parseWaitTime(String waitTime) {
    final match = RegExp(r'(\d+)').firstMatch(waitTime);
    return match != null ? int.parse(match.group(1)!) : 999;
  }

  QueueStatus _statusFrom(int minutes) {
    if (minutes < 15) return QueueStatus.open;
    if (minutes < 25) return QueueStatus.busy;
    return QueueStatus.closedSoon;
  }

  int _statusRank(QueueStatus s) {
    switch (s) {
      case QueueStatus.open:
        return 0;
      case QueueStatus.busy:
        return 1;
      case QueueStatus.closedSoon:
        return 2;
    }
  }

  List<FavoriteQueueItem> _buildFavorites(Set<String> favoriteIds) {
    final favorites = mockQueueItems
        .where((item) => favoriteIds.contains(item.id))
        .where((item) => _dismissedItems[item.id] != true)
        .map((item) {
      final mins = _parseWaitTime(item.waitTime);
      return FavoriteQueueItem(
        id: item.id,
        name: item.name,
        category: item.category,
        waitTime: item.waitTime,
        imageUrl: item.imageUrl,
        distance: '0.${(item.id.hashCode % 9) + 1} mi',
        lastJoined:
            DateTime.now().subtract(Duration(days: (item.id.hashCode % 7))),
        status: _statusFrom(mins),
        peopleInQueue: item.currentQueueSize ?? 0,
        isOpen: item.isOpen,
      );
    }).toList();

    // sort with your existing logic
    favorites.sort((a, b) {
      if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;

      final s = _statusRank(a.status).compareTo(_statusRank(b.status));
      if (s != 0) return s;

      final aw = _parseWaitTime(a.waitTime);
      final bw = _parseWaitTime(b.waitTime);
      if (aw != bw) return aw.compareTo(bw);

      return b.lastJoined.compareTo(a.lastJoined);
    });

    return favorites;
  }

  Future<void> _handleJoinQueue(
  BuildContext context,
  FavoriteQueueItem item,
) async {
  final actions = CustomerActions();
  final messenger = ScaffoldMessenger.of(context);

  try {
    // call the Cloud Function (business-side join)
    await actions.joinQueue(item.id);

    // write to users/{uid}/memberships/{queueId}
    await MembershipService.instance.upsertMembership(item.id);

    messenger.showSnackBar(
      SnackBar(
        content: Text('Joined the ${item.name} queue!'),
      ),
    );
  } on FirebaseFunctionsException catch (e) {
    messenger.showSnackBar(
      SnackBar(
        content: Text('Could not join queue: ${e.message ?? e.code}'),
      ),
    );
  } catch (e) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Something went wrong joining the queue.'),
      ),
    );
  }
}

  void _handleUnfavorite(String id) {
    // optimistic UI
    setState(() => _dismissedItems[id] = true);

    // update Firestore
    _favoritesService.removeFavorite(id);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Removed from favorites'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.black87,
        action: SnackBarAction(
          label: 'Undo',
          textColor: const Color(0xFFFF6B35),
          onPressed: () {
            setState(() => _dismissedItems.remove(id));
            _favoritesService.addFavorite(id);
          },
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Favorites'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.black,
      ),
      body: SafeArea(
        child: StreamBuilder<Set<String>>(
          stream: _favoritesService.favoriteIdsStream(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final favoriteIds = snapshot.data ?? <String>{};
            final favorites = _buildFavorites(favoriteIds);

            if (favorites.isEmpty) {
              return _EmptyState();
            }

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              itemCount: favorites.length,
              itemBuilder: (context, i) {
                final item = favorites[i];
                return _FavoriteCard(
                  item: item,
                  index: i,
                  onJoin: () => _handleJoinQueue(context, item),
                  onUnfavorite: () => _handleUnfavorite(item.id),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            CircleAvatar(
              radius: 32,
              backgroundColor: Color(0x142563EB),
              child: Icon(Icons.favorite_border,
                  size: 32, color: Color(0xFF2563EB)),
            ),
            SizedBox(height: 16),
            Text('No favorites yet',
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            SizedBox(height: 4),
            Text('Start exploring to save places',
                style: TextStyle(fontSize: 14, color: Color(0xFF64748B))),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Favorite card
// ---------------------------------------------------------------------------

class _FavoriteCard extends StatefulWidget {
  final FavoriteQueueItem item;
  final int index;
  final VoidCallback onJoin;
  final VoidCallback onUnfavorite;

  const _FavoriteCard({
    super.key,
    required this.item,
    required this.index,
    required this.onJoin,
    required this.onUnfavorite,
  });

  @override
  State<_FavoriteCard> createState() => _FavoriteCardState();
}

class _FavoriteCardState extends State<_FavoriteCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer;
  bool _isPressed = false;
  bool _isJoining = false;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    if (widget.item.status == QueueStatus.open) {
      _shimmer.repeat();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }
  
  Color _statusColor() {
    if (!widget.item.isOpen) return const Color(0xFF94A3B8);
    switch (widget.item.status) {
      case QueueStatus.open:
        return const Color(0xFF10B981);
      case QueueStatus.busy:
        return const Color(0xFFF59E0B);
      case QueueStatus.closedSoon:
        return const Color(0xFFF43F5E);
    }
  }

  String _statusText() =>
      widget.item.isOpen ? 'Join Queue' : 'Closed';

  void _joinWithAnim() async {
    setState(() => _isJoining = true);
    await Future.delayed(const Duration(milliseconds: 400));
    widget.onJoin();
    if (mounted) setState(() => _isJoining = false);
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 200 + (widget.index * 50)),
      tween: Tween(begin: 0, end: 1),
      curve: Curves.easeOut,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child:
            Transform.translate(offset: Offset(0, 10 * (1 - t)), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Dismissible(
          key: Key(widget.item.id),
          direction: DismissDirection.endToStart,
          confirmDismiss: (direction) async {
            widget.onUnfavorite();
            return true;
          },
          background: Container(),
          secondaryBackground: _swipeBg(),
          child: GestureDetector(
            onTapDown: (_) => setState(() => _isPressed = true),
            onTapUp: (_) => setState(() => _isPressed = false),
            onTapCancel: () => setState(() => _isPressed = false),
            onTap: widget.item.isOpen ? _joinWithAnim : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              transform: Matrix4.identity()
                ..scale(_isPressed ? 0.98 : 1.0),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: const Color(0xFFE2E8F0), width: 1),
                boxShadow: _isPressed
                    ? []
                    : [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        )
                      ],
              ),
              child: Stack(
                children: [
                  if (widget.item.status == QueueStatus.open)
                    AnimatedBuilder(
                      animation: _shimmer,
                      builder: (_, __) => Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: ShaderMask(
                            shaderCallback: (bounds) =>
                                LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.transparent,
                                const Color(0xFF60A5FA)
                                    .withOpacity(0.06),
                                Colors.transparent,
                              ],
                              stops: [
                                _shimmer.value - 0.3,
                                _shimmer.value,
                                _shimmer.value + 0.3,
                              ],
                            ).createShader(bounds),
                            child: Container(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Stack(
                            children: [
                              Image.network(
                                widget.item.imageUrl,
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                              ),
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      _statusColor()
                                          .withOpacity(0.18),
                                      Colors.transparent
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      widget.item.name,
                                      maxLines: 1,
                                      overflow:
                                          TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight:
                                            FontWeight.w600,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: _statusColor(),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Favorite',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  _metaPill(
                                    '${widget.item.peopleInQueue}',
                                    Icons.people_outline,
                                    _statusColor(),
                                  ),
                                  const SizedBox(width: 6),
                                  _metaPill(
                                    widget.item.waitTime,
                                    Icons.schedule_rounded,
                                    _statusColor(),
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    '•',
                                    style: TextStyle(
                                        color:
                                            Color(0xFF94A3B8)),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    widget.item.distance,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF94A3B8),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _isJoining
                            ? const SizedBox(
                                width: 88,
                                height: 56,
                                child: Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                              )
                            : Container(
                                padding:
                                    const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8),
                                decoration: BoxDecoration(
                                  color: widget.item.isOpen
                                      ? _statusColor()
                                          .withOpacity(0.1)
                                      : const Color(0xFFF1F5F9),
                                  borderRadius:
                                      BorderRadius.circular(8),
                                  border: Border.all(
                                    color: widget.item.isOpen
                                        ? _statusColor()
                                            .withOpacity(0.2)
                                        : const Color(
                                            0xFFE2E8F0),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize:
                                      MainAxisSize.min,
                                  children: [
                                    Icon(
                                      widget.item.isOpen
                                          ? Icons
                                              .add_circle_outline
                                          : Icons.lock_outline,
                                      size: 20,
                                      color: widget.item.isOpen
                                          ? _statusColor()
                                          : const Color(
                                              0xFF94A3B8),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _statusText(),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight:
                                            FontWeight.w600,
                                        color: widget.item.isOpen
                                            ? _statusColor()
                                            : const Color(
                                                0xFF94A3B8),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _swipeBg() {
    const color = Color(0xFFEF4444);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            color.withOpacity(0.15),
            color.withOpacity(0.2),
          ],
          stops: const [0.0, 0.5, 1.0],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.4), width: 2),
      ),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.delete_outline, color: color, size: 28),
          const SizedBox(height: 4),
          Text(
            'Remove',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaPill(String text, IconData icon, Color color) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
