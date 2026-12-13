import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/chat_models.dart';
import '../../models/local_account.dart';
import '../../services/chat_service.dart';
import 'chatpage.dart';
import 'find_users_screen.dart';
import 'create_group_chat_screen.dart';
import 'contact_requests_screen.dart';

class ChatScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  const ChatScreen({super.key, this.onOpenDrawer});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final ChatService _chatService;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';
  Set<String> _mutualContactIds = {};

  @override
  void initState() {
    super.initState();
    _chatService = ChatService();
    _loadMutualContacts();
  }

  Future<void> _loadMutualContacts() async {
    final accountRepo = _chatService.accountRepository;
    if (accountRepo != null) {
      try {
        final contacts = await accountRepo.fetchMutualContacts();
        if (mounted) {
          setState(() {
            _mutualContactIds = contacts.map((c) => c.id).toSet();
          });
        }
      } catch (e) {
        debugPrint('Error loading mutual contacts: $e');
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: StreamBuilder<List<ChatRoom>>(
          stream: _chatService.chatRoomsStream,
          initialData: _chatService.chatRooms,
          builder: (context, snapshot) {
            final rooms = snapshot.data ?? [];
            
            final filtered = rooms.where((r) {
              final roomName = r.name ?? r.otherParticipant.displayName;
              final matchesSearch = roomName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                  (r.lastMessage?.content.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false);
              
              if (_selectedCategory == 'Unread') return matchesSearch && r.unreadCount > 0;
              if (_selectedCategory == 'Friends') {
                return matchesSearch && !r.isGroup && _mutualContactIds.contains(r.otherParticipant.id);
              }
              if (_selectedCategory == 'Groups') return matchesSearch && r.isGroup;
              if (_selectedCategory == 'People') return matchesSearch && !r.isGroup;
              return matchesSearch;
            }).toList();

            return Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(child: _buildSearchBar()),
                      
                      // Active users / Recent chats horizontal list
                      SliverToBoxAdapter(child: _buildActiveUsers(rooms)),

                      const SliverToBoxAdapter(child: SizedBox(height: 8)),
                      SliverToBoxAdapter(child: _buildCategories()),
                      const SliverToBoxAdapter(child: SizedBox(height: 4)),

                      if (snapshot.connectionState == ConnectionState.waiting && rooms.isEmpty)
                        const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: CircularProgressIndicator(color: Color(0xFF184938)),
                          ),
                        )
                      else if (filtered.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: _buildEmptyState(isSearch: _searchQuery.isNotEmpty),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.only(bottom: 20),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final itemIndex = index ~/ 2;
                                if (index.isOdd) {
                                  return const Divider(
                                    height: 1,
                                    indent: 86,
                                    endIndent: 20,
                                    color: Color(0xFFF0F4F1),
                                  );
                                }
                                return _buildChatItem(
                                  context,
                                  filtered[itemIndex],
                                );
                              },
                              childCount: filtered.isEmpty ? 0 : filtered.length * 2 - 1,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: _buildBottomActions(),
    );
  }

  Widget _buildBottomActions() {
    final accountRepo = _chatService.accountRepository;
    if (accountRepo == null) return const SizedBox.shrink();

    return Container(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 8 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFF0F4F1), width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildMessengerNavItem(
            icon: Icons.person_search_rounded,
            label: 'Find Users',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => FindUsersScreen(accountRepository: accountRepo)),
            ),
          ),
          _buildMessengerNavItem(
            icon: Icons.group_add_rounded,
            label: 'New Group',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => CreateGroupChatScreen(accountRepository: accountRepo)),
            ),
          ),
          FutureBuilder<List<LocalAccount>>(
            future: accountRepo.fetchIncomingRequests(),
            builder: (context, snapshot) {
              final hasRequests = snapshot.hasData && snapshot.data!.isNotEmpty;
              return _buildMessengerNavItem(
                icon: Icons.notifications_rounded,
                label: 'Requests',
                hasBadge: hasRequests,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ContactRequestsScreen(accountRepository: accountRepo),
                  ),
                ).then((_) {
                  setState(() {});
                  _loadMutualContacts();
                }),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMessengerNavItem({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool hasBadge = false,
  }) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  icon,
                  size: 24,
                  color: const Color(0xFF184938),
                ),
                if (hasBadge)
                  Positioned(
                    right: -4,
                    top: -2,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE53935),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF152C22),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState({bool isSearch = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40.0),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: Color(0xFFEEF5EF),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isSearch ? Icons.search_off_rounded : Icons.chat_bubble_outline_rounded,
                size: 40,
                color: const Color(0xFF184938),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              isSearch ? 'No matches found' : 'No conversations yet',
              textAlign: TextAlign.center,
              style: GoogleFonts.manrope(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF152C22),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isSearch 
                  ? 'We couldn\'t find any messages matching "$_searchQuery". Try a different search term.' 
                  : 'Start a conversation with other riders or fitters to see your messages here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: const Color(0xFF5E7065),
                fontSize: 14,
                height: 1.5,
              ),
            ),
            if (!isSearch) ...[
              const SizedBox(height: 24),
              SizedBox(
                width: 200,
                child: ElevatedButton(
                  onPressed: () {
                    final accountRepo = _chatService.accountRepository;
                    if (accountRepo != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => FindUsersScreen(accountRepository: accountRepo),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF184938),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14.0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.0),
                    ),
                  ),
                  child: Text(
                    'Find riders',
                    style: GoogleFonts.manrope(
                      fontSize: 14.0,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (widget.onOpenDrawer != null) ...[
            _buildHeaderIconButton(
              icon: Icons.menu_rounded,
              onPressed: widget.onOpenDrawer!,
            ),
            const SizedBox(width: 12),
          ],
          Text(
            'Messages',
            style: GoogleFonts.manrope(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF152C22),
              letterSpacing: -0.5,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveUsers(List<ChatRoom> rooms) {
    final accountRepo = _chatService.accountRepository;
    if (accountRepo == null) return const SizedBox.shrink();

    return FutureBuilder<List<LocalAccount>>(
      future: accountRepo.fetchMutualContacts(),
      builder: (context, contactsSnapshot) {
        final contacts = contactsSnapshot.data ?? [];

        // Merge active 1-on-1 chats and contacts
        final List<dynamic> items = [];
        final Set<String> addedIds = {};

        // Add people from active rooms (1-on-1) first
        for (final room in rooms.where((r) => !r.isGroup)) {
          items.add(room);
          addedIds.add(room.otherParticipant.id);
        }

        // Add contacts who don't have a room yet
        for (final contact in contacts) {
          if (!addedIds.contains(contact.id)) {
            items.add(contact);
            addedIds.add(contact.id);
          }
        }

        if (items.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Text(
                'CONTACTS & RECENT',
                style: GoogleFonts.manrope(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF8A998E),
                  letterSpacing: 1.2,
                ),
              ),
            ),
            Container(
              height: 100, // Increased height to accommodate name
              margin: const EdgeInsets.only(bottom: 8.0),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  final String id = item is ChatRoom ? item.otherParticipant.id : (item as LocalAccount).id;
                  final String name = item is ChatRoom
                      ? (item.otherParticipant.firstName ?? item.otherParticipant.username)
                      : ((item as LocalAccount).firstName.isNotEmpty ? item.firstName : item.username);
                  final String? avatarUrl = item is ChatRoom ? item.otherParticipant.avatarUrl : (item as LocalAccount).avatarUrl;
                  final bool isOnline = item is ChatRoom ? item.otherParticipant.isOnline : false;

                  return GestureDetector(
                    onTap: () async {
                      final roomId = await _chatService.getOrCreate1on1Chat(id);
                      if (context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ChatPage(
                              roomId: roomId,
                              otherParticipant: item is ChatRoom
                                  ? item.otherParticipant
                                  : ChatParticipant(
                                      id: id,
                                      username: (item as LocalAccount).username,
                                      firstName: item.firstName,
                                      lastName: item.lastName,
                                      avatarUrl: item.avatarUrl,
                                    ),
                              isGroup: item is ChatRoom ? item.isGroup : false,
                              roomName: item is ChatRoom ? item.name : null,
                              communityId: item is ChatRoom ? item.communityId : null,
                            ),
                          ),
                        );
                      }
                    },
                    child: Container(
                      width: 64,
                      margin: const EdgeInsets.only(right: 20),
                      child: Column(
                        children: [
                          Stack(
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFFF0F4F1),
                                  border: Border.all(color: const Color(0xFFE4ECE5), width: 1),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(30),
                                  child: avatarUrl != null && avatarUrl.isNotEmpty
                                      ? Image.network(
                                          avatarUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => _buildAvatarPlaceholder(ChatParticipant(id: id, username: name, firstName: name)),
                                        )
                                      : _buildAvatarPlaceholder(ChatParticipant(id: id, username: name, firstName: name)),
                                ),
                              ),
                              if (isOnline)
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    width: 16,
                                    height: 16,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF4CAF50),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 2.5),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF152C22),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeaderIconButton({required IconData icon, required VoidCallback onPressed}) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF0F4F1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        icon: Icon(icon, color: const Color(0xFF184938), size: 24),
        onPressed: onPressed,
      ),
    );
  }

  Widget _buildAvatarPlaceholder(ChatParticipant participant) {
    return Container(
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF184938), Color(0xFF2D6451)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Text(
        participant.displayName[0].toUpperCase(),
        style: GoogleFonts.manrope(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildChatItem(BuildContext context, ChatRoom room) {
    final lastMsg = room.lastMessage;
    final isMe = lastMsg?.senderId == _chatService.currentUser?.id;
    
    String timeStr = '';
    if (lastMsg != null) {
      final now = DateTime.now();
      final diff = now.difference(lastMsg.createdAt);
      if (diff.inDays > 0) {
        timeStr = '${diff.inDays}d';
      } else if (diff.inHours > 0) {
        timeStr = '${diff.inHours}h';
      } else if (diff.inMinutes > 0) {
        timeStr = '${diff.inMinutes}m';
      } else {
        timeStr = 'now';
      }
    }

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatPage(
              roomId: room.id,
              otherParticipant: room.otherParticipant,
              roomName: room.name,
              isGroup: room.isGroup,
              communityId: room.communityId,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0),
        decoration: BoxDecoration(
          color: room.unreadCount > 0 ? const Color(0xFFF0F7F2) : Colors.transparent,
        ),
        child: Row(
          children: [
            Stack(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F4F1),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: room.unreadCount > 0 ? const Color(0xFF184938).withValues(alpha: 0.2) : const Color(0xFFE4ECE5),
                      width: 1.5,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: room.otherParticipant.avatarUrl != null
                        ? Image.network(
                            room.otherParticipant.avatarUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _buildAvatarPlaceholder(room.otherParticipant),
                          )
                        : _buildAvatarPlaceholder(room.otherParticipant),
                  ),
                ),
                if (!room.isGroup && room.otherParticipant.isOnline)
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: const Color(0xFF4CAF50),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                room.name ?? room.otherParticipant.displayName,
                                style: GoogleFonts.manrope(
                                  fontSize: 16,
                                  fontWeight: room.unreadCount > 0 ? FontWeight.w800 : FontWeight.w700,
                                  color: const Color(0xFF152C22),
                                  letterSpacing: -0.2,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (room.communityId != null) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF184938).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: const Color(0xFF184938).withValues(alpha: 0.2),
                                    width: 0.5,
                                  ),
                                ),
                                child: Text(
                                  'COMMUNITY',
                                  style: GoogleFonts.inter(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF184938),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        timeStr,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: room.unreadCount > 0 ? const Color(0xFF184938) : const Color(0xFF8A998E),
                          fontWeight: room.unreadCount > 0 ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isMe ? 'You: ${lastMsg?.content ?? ''}' : (lastMsg?.content ?? 'No messages yet'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: room.unreadCount > 0 
                                ? const Color(0xFF152C22) 
                                : const Color(0xFF5E7065),
                            fontWeight: room.unreadCount > 0 ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (room.unreadCount > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF184938),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${room.unreadCount}',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14.0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.0),
          border: Border.all(color: const Color(0xFFE4ECE5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.search_rounded, color: Color(0xFF8A998E), size: 22),
            const SizedBox(width: 10.0),
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: const Color(0xFF152C22)),
                decoration: InputDecoration(
                  hintText: 'Search chats...',
                  hintStyle: GoogleFonts.inter(
                    color: const Color(0xFF8A998E),
                    fontSize: 14,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            if (_searchQuery.isNotEmpty) ...[
              const SizedBox(width: 8.0),
              GestureDetector(
                onTap: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                  });
                },
                child: const Icon(Icons.clear_rounded, color: Color(0xFF8A998E), size: 18),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCategories() {
    final categories = ['All', 'Unread', 'Friends', 'Groups', 'People'];
    return Container(
      height: 38,
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20.0),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final isSelected = categories[index] == _selectedCategory;
          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedCategory = categories[index];
              });
              if (_selectedCategory == 'Friends') {
                _loadMutualContacts();
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              margin: const EdgeInsets.only(right: 12.0),
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF184938) : Colors.white,
                borderRadius: BorderRadius.circular(20.0),
                border: Border.all(
                  color: isSelected ? const Color(0xFF184938) : const Color(0xFFE5EBE6),
                  width: 1.5,
                ),
                boxShadow: isSelected ? [
                  BoxShadow(
                    color: const Color(0xFF184938).withValues(alpha: 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  )
                ] : null,
              ),
              alignment: Alignment.center,
              child: Text(
                categories[index],
                style: GoogleFonts.inter(
                  color: isSelected ? Colors.white : const Color(0xFF5E7065),
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
