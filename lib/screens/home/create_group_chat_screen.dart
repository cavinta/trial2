import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/chat_models.dart';
import '../../models/local_account.dart';
import '../../models/registration_data.dart';
import '../../services/chat_service.dart';
import '../../services/account_repository.dart';
import 'chatpage.dart';

class CreateGroupChatScreen extends StatefulWidget {
  final AccountRepository accountRepository;

  const CreateGroupChatScreen({super.key, required this.accountRepository});

  @override
  State<CreateGroupChatScreen> createState() => _CreateGroupChatScreenState();
}

class _CreateGroupChatScreenState extends State<CreateGroupChatScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _groupNameController = TextEditingController();
  final Set<String> _selectedUserIds = {};
  final Map<String, LocalAccount> _selectedUsers = {};
  
  List<LocalAccount> _filteredUsers = [];
  bool _isLoading = false;
  bool _isCreating = false;

  @override
  void initState() {
    super.initState();
    _fetchRecentUsers();
  }

  Future<void> _fetchRecentUsers() async {
    setState(() => _isLoading = true);
    try {
      final results = await widget.accountRepository.fetchRecentUsers();
      setState(() {
        _filteredUsers = results;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _filterUsers(String query) async {
    if (query.isEmpty) {
      _fetchRecentUsers();
      return;
    }
    setState(() => _isLoading = true);
    try {
      final results = await widget.accountRepository.searchUsers(query);
      setState(() {
        _filteredUsers = results;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _toggleUserSelection(LocalAccount user) {
    setState(() {
      if (_selectedUserIds.contains(user.id)) {
        _selectedUserIds.remove(user.id);
        _selectedUsers.remove(user.id);
      } else {
        _selectedUserIds.add(user.id);
        _selectedUsers[user.id] = user;
      }
    });
  }

  Future<void> _createGroup() async {
    if (_groupNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a group name')),
      );
      return;
    }

    if (_selectedUserIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one participant')),
      );
      return;
    }

    setState(() => _isCreating = true);
    try {
      final chatService = ChatService();
      final roomId = await chatService.createGroupChat(
        _groupNameController.text.trim(),
        _selectedUserIds.toList(),
      );

      if (mounted) {
        // Find one of the selected users to pass as a placeholder "otherParticipant" 
        // if the UI expects it for groups (usually ChatPage handles it if it's a group)
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => ChatPage(
              roomId: roomId,
              otherParticipant: ChatParticipant(id: 'group', username: _groupNameController.text.trim()),
              roomName: _groupNameController.text.trim(),
              isGroup: true,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error creating group: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Color(0xFF152C22)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'New Group',
          style: GoogleFonts.manrope(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF152C22),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _selectedUserIds.isNotEmpty && !_isCreating ? _createGroup : null,
            child: _isCreating 
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF184938)))
              : Text(
                  'Create',
                  style: GoogleFonts.manrope(
                    fontWeight: FontWeight.w700,
                    color: _selectedUserIds.isNotEmpty ? const Color(0xFF184938) : Colors.grey,
                  ),
                ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10),
            child: TextField(
              controller: _groupNameController,
              decoration: InputDecoration(
                hintText: 'Group Name',
                hintStyle: GoogleFonts.inter(color: const Color(0xFF75877C)),
                border: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: const UnderlineInputBorder(
                  borderSide: BorderSide(color: Color(0xFF184938)),
                ),
              ),
              style: GoogleFonts.manrope(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F4F1),
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _filterUsers,
                decoration: InputDecoration(
                  hintText: 'Add participants...',
                  hintStyle: GoogleFonts.inter(color: const Color(0xFF75877C)),
                  border: InputBorder.none,
                  icon: const Icon(Icons.search, color: Color(0xFF75877C), size: 20),
                ),
              ),
            ),
          ),
          if (_selectedUsers.isNotEmpty)
            Container(
              height: 90,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: _selectedUsers.values.map((user) => _buildSelectedUserTag(user)).toList(),
              ),
            ),
          const Divider(height: 1),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    itemCount: _filteredUsers.length,
                    itemBuilder: (context, index) {
                      final user = _filteredUsers[index];
                      final isSelected = _selectedUserIds.contains(user.id);
                      final displayName = '${user.firstName} ${user.lastName}';
                      
                      return ListTile(
                        onTap: () => _toggleUserSelection(user),
                        leading: Stack(
                          children: [
                            CircleAvatar(
                              backgroundColor: const Color(0xFF184938),
                              child: Text(
                                user.firstName.isNotEmpty ? user.firstName[0] : 'U',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            if (isSelected)
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.check_circle,
                                    color: Color(0xFF184938),
                                    size: 18,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        title: Text(
                          displayName,
                          style: GoogleFonts.manrope(
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: const Color(0xFF152C22),
                          ),
                        ),
                        subtitle: Text(
                          '@${user.username}',
                          style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF5E7065)),
                        ),
                        trailing: Checkbox(
                          value: isSelected,
                          onChanged: (_) => _toggleUserSelection(user),
                          activeColor: const Color(0xFF184938),
                          shape: const CircleBorder(),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedUserTag(LocalAccount user) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      child: Column(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: const Color(0xFFEEF5EF),
                child: Text(
                  user.firstName.isNotEmpty ? user.firstName[0] : 'U',
                  style: const TextStyle(color: Color(0xFF184938), fontWeight: FontWeight.bold),
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: GestureDetector(
                  onTap: () => _toggleUserSelection(user),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(color: Colors.grey, shape: BoxShape.circle),
                    child: const Icon(Icons.close, size: 12, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 60,
            child: Text(
              user.firstName,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w500),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
