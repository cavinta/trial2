import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'chatpage.dart';
import '../../services/chat_service.dart';
import '../../services/account_repository.dart';
import '../../models/local_account.dart';
import '../../models/registration_data.dart';
import '../../models/chat_models.dart';

class FindUsersScreen extends StatefulWidget {
  final AccountRepository accountRepository;
  final String? roomId;

  const FindUsersScreen({
    super.key,
    required this.accountRepository,
    this.roomId,
  });

  @override
  State<FindUsersScreen> createState() => _FindUsersScreenState();
}

class _FindUsersScreenState extends State<FindUsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<LocalAccount> _filteredUsers = [];
  final Map<String, ContactRelationship> _relationships = {};
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchRecentUsers();
  }

  Future<void> _fetchRelationships(List<LocalAccount> users) async {
    for (final user in users) {
      if (!_relationships.containsKey(user.id)) {
        try {
          final rel = await widget.accountRepository.getContactRelationship(user.id);
          if (mounted) {
            setState(() {
              _relationships[user.id] = rel;
            });
          }
        } catch (e) {
          debugPrint('Error fetching relationship for ${user.id}: $e');
        }
      }
    }
  }

  Future<void> _fetchRecentUsers() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final results = await widget.accountRepository.fetchRecentUsers();
      if (mounted) {
        setState(() {
          _filteredUsers = results;
          _isLoading = false;
        });
        _fetchRelationships(results);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _filterUsers(String query) async {
    if (query.isEmpty) {
      _fetchRecentUsers();
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final results = await widget.accountRepository.searchUsers(query);
      if (mounted) {
        setState(() {
          _filteredUsers = results;
          _isLoading = false;
        });
        _fetchRelationships(results);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _getRoleString(LocalAccount user) {
    if (user.roles.contains(AccountRole.fitter)) return 'Bicycle Fitter';
    if (user.roles.contains(AccountRole.cyclist)) return 'Cyclist';
    if (user.roles.contains(AccountRole.aspirant)) return 'Aspirant';
    return 'User';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF152C22)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Find Users',
          style: GoogleFonts.manrope(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF152C22),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              decoration: BoxDecoration(
                color: const Color(0xFFE8EDE9),
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _filterUsers,
                decoration: InputDecoration(
                  hintText: 'Search by name...',
                  hintStyle: GoogleFonts.inter(
                    color: const Color(0xFF75877C),
                  ),
                  border: InputBorder.none,
                  icon: const Icon(Icons.search, color: Color(0xFF75877C), size: 20),
                ),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredUsers.isEmpty
                    ? Center(
                        child: Text(
                          _searchController.text.isEmpty
                              ? 'Type a name to search'
                              : 'No users found',
                          style: GoogleFonts.inter(color: const Color(0xFF75877C)),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 20.0),
                        itemCount: _filteredUsers.length,
                        separatorBuilder: (context, index) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final user = _filteredUsers[index];
                          final displayName = '${user.firstName} ${user.lastName}';
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(vertical: 8.0),
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFF184938),
                              child: Text(
                                user.firstName.isNotEmpty ? user.firstName[0] : 'U',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            title: Text(
                              displayName,
                              style: GoogleFonts.manrope(
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF152C22),
                              ),
                            ),
                            subtitle: Text(
                              _getRoleString(user),
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: const Color(0xFF5E7065),
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (widget.roomId != null)
                                  ElevatedButton(
                                    onPressed: () async {
                                      try {
                                        await ChatService().addUserToRoom(widget.roomId!, user.id);
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Added ${user.firstName} to group')),
                                        );
                                        Navigator.pop(context);
                                      } catch (e) {
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Failed to add user')),
                                        );
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF184938),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    child: const Text('Add'),
                                  )
                                else
                                  _buildRelationshipAction(user),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildRelationshipAction(LocalAccount user) {
    final relationship = _relationships[user.id];

    if (relationship == null) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF184938)),
      );
    }

    final iAddedThem = relationship.iAddedThem;
    final theyAddedMe = relationship.theyAddedMe;
    final isMutual = relationship.isMutual;

    if (isMutual) {
      return TextButton(
        onPressed: () => _openChat(user),
        style: TextButton.styleFrom(
          foregroundColor: const Color(0xFF184938),
        ),
        child: const Text('Message'),
      );
    }

    if (iAddedThem) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          'Pending',
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade600,
          ),
        ),
      );
    }

    return ElevatedButton(
      onPressed: () async {
        final oldRel = _relationships[user.id];
        // Optimistic UI update
        setState(() {
          _relationships[user.id] = ContactRelationship(
            iAddedThem: true,
            theyAddedMe: theyAddedMe,
            isMutual: theyAddedMe,
          );
        });

        try {
          await widget.accountRepository.addContact(user.id);
          if (!mounted) return;
          
          final message = theyAddedMe ? 'Contact confirmed!' : 'Contact request sent!';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: const Color(0xFF184938),
            ),
          );

          // Sync with server state to be sure
          final newRel = await widget.accountRepository.getContactRelationship(user.id);
          if (mounted) {
            setState(() {
              _relationships[user.id] = newRel;
            });
          }
        } catch (e) {
          if (!mounted) return;
          // Revert optimistic update on failure
          if (oldRel != null) {
            setState(() {
              _relationships[user.id] = oldRel;
            });
          } else {
            setState(() {
              _relationships.remove(user.id);
            });
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: ${e.toString()}')),
          );
        }
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF184938),
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      child: Text(theyAddedMe ? 'Confirm' : 'Add'),
    );
  }

  Future<void> _openChat(LocalAccount user) async {
    final chatService = ChatService();
    try {
      final roomId = await chatService.getOrCreate1on1Chat(user.id);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ChatPage(
            roomId: roomId,
            otherParticipant: ChatParticipant(
              id: user.id,
              username: user.username,
              firstName: user.firstName,
              lastName: user.lastName,
              avatarUrl: user.avatarUrl,
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }
}
