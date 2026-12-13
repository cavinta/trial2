import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:async';
import '../../models/chat_models.dart';
import '../../services/chat_service.dart';
import '../../services/account_repository.dart';
import 'find_users_screen.dart';

class ChatPage extends StatefulWidget {
  final String roomId;
  final ChatParticipant otherParticipant;
  final String? roomName;
  final bool isGroup;
  final String? communityId;

  const ChatPage({
    super.key,
    required this.roomId,
    required this.otherParticipant,
    this.roomName,
    this.isGroup = false,
    this.communityId,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  final ChatService _chatService = ChatService();
  final ImagePicker _picker = ImagePicker();
  Timer? _typingTimer;
  ContactRelationship? _relationship;
  bool _isCheckingRelationship = false;

  @override
  void initState() {
    super.initState();
    _chatService.setActiveRoom(widget.roomId);
    if (!widget.isGroup && widget.communityId == null && widget.roomName == null) {
      _checkRelationship();
    }
  }

  Future<void> _checkRelationship() async {
    final repo = _chatService.accountRepository;
    if (repo == null || widget.otherParticipant.id == 'group') return;

    setState(() => _isCheckingRelationship = true);
    try {
      final rel = await repo.getContactRelationship(widget.otherParticipant.id);
      if (mounted) {
        setState(() {
          _relationship = rel;
          _isCheckingRelationship = false;
        });
      }
    } catch (e) {
      debugPrint('Error checking relationship: $e');
      if (mounted) {
        setState(() => _isCheckingRelationship = false);
      }
    }
  }

  @override
  void dispose() {
    _chatService.setActiveRoom(null);
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) {
      _sendLike();
      return;
    }

    _chatService.setTypingStatus(widget.roomId, false);
    _typingTimer?.cancel();

    _chatService.sendMessage(
      widget.roomId,
      text,
    );
    _messageController.clear();
    setState(() {}); // Clear the send/like button state
    _scrollToBottom();
    _focusNode.requestFocus();
  }

  void _sendLike() {
    _chatService.sendMessage(
      widget.roomId,
      '👍',
      type: 'like',
    );
    _scrollToBottom();
  }

  Future<void> _sendImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      await _chatService.sendMessage(
        widget.roomId,
        'Image',
        type: 'image',
        filePath: image.path,
      );
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatTime(DateTime timestamp) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(timestamp.year, timestamp.month, timestamp.day);
    
    final hour = timestamp.hour > 12 ? timestamp.hour - 12 : (timestamp.hour == 0 ? 12 : timestamp.hour);
    final minute = timestamp.minute.toString().padLeft(2, '0');
    final period = timestamp.hour >= 12 ? 'PM' : 'AM';
    final timeStr = '$hour:$minute $period';

    if (date == today) {
      return timeStr;
    } else if (date == today.subtract(const Duration(days: 1))) {
      return 'Yesterday, $timeStr';
    } else {
      return '${timestamp.day}/${timestamp.month}/${timestamp.year}, $timeStr';
    }
  }

  String _formatLastSeen(DateTime lastSeen) {
    final diff = DateTime.now().difference(lastSeen);
    if (diff.inMinutes < 1) return 'Active just now';
    if (diff.inMinutes < 60) return 'Active ${diff.inMinutes}m ago';
    if (diff.inHours < 24) return 'Active ${diff.inHours}h ago';
    return 'Active ${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    const Color chatBgColor = Color(0xFFF7F9F6);
    
    return Scaffold(
      backgroundColor: chatBgColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.white,
        leadingWidth: 40,
        leading: Padding(
          padding: const EdgeInsets.only(left: 8.0),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF152C22), size: 20),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        titleSpacing: 8,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: Color(0xFF184938),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                (widget.roomName ?? widget.otherParticipant.displayName)[0].toUpperCase(),
                style: GoogleFonts.manrope(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.roomName ?? widget.otherParticipant.displayName,
                    style: GoogleFonts.manrope(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF152C22),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  StreamBuilder<Set<String>>(
                    stream: _chatService.getTypingUsersStream(widget.roomId),
                    builder: (context, typingSnapshot) {
                      final isTyping = typingSnapshot.data?.contains(widget.otherParticipant.id) ?? false;
                      
                      if (isTyping) {
                        return Text(
                          'typing...',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF184938),
                            fontWeight: FontWeight.w600,
                            fontStyle: FontStyle.italic,
                          ),
                        );
                      }

                      return Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: widget.otherParticipant.isOnline 
                                  ? const Color(0xFF86CE90) 
                                  : const Color(0xFFBDC8C0),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            widget.otherParticipant.isOnline 
                                ? 'Active now' 
                                : (widget.otherParticipant.lastSeenAt != null 
                                    ? _formatLastSeen(widget.otherParticipant.lastSeenAt!)
                                    : 'Offline'),
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF75877C),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_outlined, color: Color(0xFF5E7065)),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => FindUsersScreen(
                    accountRepository: _chatService.accountRepository!,
                    roomId: widget.roomId,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.info_outline_rounded, color: Color(0xFF5E7065)),
            onPressed: () {},
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: const Color(0xFFE5EBE6),
            height: 1.0,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _chatService.getMessagesStream(widget.roomId),
              builder: (context, snapshot) {
                final messages = snapshot.data ?? [];

                return Column(
                  children: [
                    if (!widget.isGroup && widget.communityId == null && widget.roomName == null && _relationship != null && !_relationship!.isMutual)
                      _buildMutualRequirementBanner(),
                    Expanded(
                      child: ListView.builder(
                        controller: _scrollController,
                        reverse: true,
                        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
                        itemCount: messages.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return StreamBuilder<Set<String>>(
                              stream: _chatService.getTypingUsersStream(widget.roomId),
                              builder: (context, typingSnapshot) {
                                final isTyping = typingSnapshot.data?.contains(widget.otherParticipant.id) ?? false;
                                if (!isTyping) return const SizedBox.shrink();
                                
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12.0),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 24,
                                        height: 24,
                                        margin: const EdgeInsets.only(right: 8),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFEEF5EF),
                                          shape: BoxShape.circle,
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          widget.otherParticipant.displayName[0].toUpperCase(),
                                          style: GoogleFonts.manrope(
                                            color: const Color(0xFF184938),
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(color: const Color(0xFFE8EDE9)),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: List.generate(3, (i) => 
                                            Container(
                                              width: 4,
                                              height: 4,
                                              margin: const EdgeInsets.symmetric(horizontal: 1),
                                              decoration: const BoxDecoration(
                                                color: Color(0xFF184938),
                                                shape: BoxShape.circle,
                                              ),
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

                      final msg = messages[index - 1];
                      final isSentByMe = msg.senderId == _chatService.currentUser?.id;
                      final timeStr = _formatTime(msg.createdAt);
                      
                      bool showTime = false;
                      if (index == messages.length) {
                        showTime = true;
                      } else if (_formatTime(messages[index].createdAt) != timeStr) {
                        showTime = true;
                      }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showTime) _buildTimestamp(timeStr),
                              GestureDetector(
                                onLongPress: isSentByMe ? () => _showDeleteDialog(msg) : null,
                                child: msg.messageType == 'like'
                                    ? _buildLikeMessage(isSentByMe)
                                    : msg.messageType == 'image'
                                        ? _buildImageMessage(msg.content, isSentByMe)
                                        : _buildMessageBubble(msg.content, isSentByMe),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  Future<void> _showDeleteDialog(ChatMessage msg) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Message', style: GoogleFonts.manrope(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to delete this message?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: GoogleFonts.manrope(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete', style: GoogleFonts.manrope(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _chatService.deleteMessage(widget.roomId, msg.id);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete message: $e')),
          );
        }
      }
    }
  }

  Widget _buildLikeMessage(bool isSent) {
    return Align(
      alignment: isSent ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: Icon(
          Icons.thumb_up_alt_rounded,
          color: const Color(0xFFFBC02D),
          size: 36,
          shadows: [
            Shadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageMessage(String url, bool isSent) {
    return Align(
      alignment: isSent ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: 240,
            constraints: const BoxConstraints(maxHeight: 320),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF5EF),
              border: Border.all(color: const Color(0xFFE8EDE9)),
            ),
            child: Image.network(
              url,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20.0),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF184938),
                    ),
                  ),
                );
              },
              errorBuilder: (context, error, stackTrace) {
                return const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.broken_image_rounded, color: Color(0xFF184938), size: 48),
                      SizedBox(height: 8),
                      Text('Failed to load image', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimestamp(String time) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16.0),
      child: Center(
        child: Text(
          time,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: const Color(0xFF75877C),
          ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(String text, bool isSent) {
    final screenWidth = MediaQuery.of(context).size.width;
    final double effectiveMaxWidth = screenWidth > 600 ? 500 : screenWidth * 0.8;

    return Align(
      alignment: isSent ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!isSent) ...[
              Container(
                width: 24,
                height: 24,
                margin: const EdgeInsets.only(bottom: 2, right: 8),
                decoration: const BoxDecoration(
                  color: Color(0xFFEEF5EF),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  widget.otherParticipant.displayName[0].toUpperCase(),
                  style: GoogleFonts.manrope(
                    color: const Color(0xFF184938),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
            Flexible(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: effectiveMaxWidth,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: isSent ? const Color(0xFF184938) : Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(22),
                    topRight: const Radius.circular(22),
                    bottomLeft: Radius.circular(isSent ? 22 : 6),
                    bottomRight: Radius.circular(isSent ? 6 : 22),
                  ),
                  border: Border.all(
                    color: isSent ? const Color(0xFF184938) : const Color(0xFFE8EDE9),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  text,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    color: isSent ? Colors.white : const Color(0xFF152C22),
                    height: 1.5,
                  ),
                ),
              ),
            ),
            if (isSent) const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildMutualRequirementBanner() {
    String message = 'You must be mutual contacts to message.';
    String actionText = 'Add Contact';
    bool showAction = true;

    if (_relationship!.iAddedThem && !_relationship!.theyAddedMe) {
      message = 'Waiting for ${_relationship!.theyAddedMe ? "confirmation" : "them to add you back"}.';
      actionText = 'Request Pending';
      showAction = false;
    } else if (_relationship!.theyAddedMe && !_relationship!.iAddedThem) {
      message = '${widget.otherParticipant.firstName ?? "User"} has added you.';
      actionText = 'Confirm';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: const Color(0xFFFFF9C4), // Light yellow
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline, color: Color(0xFFF57F17)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: const Color(0xFF5D4037),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if (showAction) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  try {
                    await _chatService.accountRepository!.addContact(widget.otherParticipant.id);
                    _checkRelationship();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed: $e')),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF184938),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(actionText),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    final bool isMutual = widget.isGroup || widget.communityId != null || widget.roomName != null || (_relationship?.isMutual ?? true); // Default to true to not flicker
    final bool hasText = _messageController.text.trim().isNotEmpty;
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 12.0),
      decoration: BoxDecoration(
        color: isMutual ? Colors.white : Colors.grey.shade50,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Opacity(
          opacity: isMutual ? 1.0 : 0.5,
          child: IgnorePointer(
            ignoring: !isMutual,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFF5E7065), size: 24),
                  onPressed: () {},
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  icon: const Icon(Icons.camera_alt_outlined, color: Color(0xFF5E7065), size: 24),
                  onPressed: _sendImage,
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F9F6),
                      borderRadius: BorderRadius.circular(24.0),
                      border: Border.all(color: const Color(0xFFE4ECE5)),
                    ),
                    child: TextField(
                      controller: _messageController,
                      focusNode: _focusNode,
                      onChanged: (val) {
                        setState(() {});
                        _chatService.setTypingStatus(widget.roomId, true);
                        _typingTimer?.cancel();
                        _typingTimer = Timer(const Duration(seconds: 2), () {
                          _chatService.setTypingStatus(widget.roomId, false);
                        });
                      },
                      onSubmitted: (_) => _sendMessage(),
                      textInputAction: TextInputAction.send,
                      maxLines: null,
                      style: GoogleFonts.inter(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: isMutual ? 'Message...' : 'Mutual contact required',
                        hintStyle: GoogleFonts.inter(
                          color: const Color(0xFF8A998E),
                          fontSize: 14,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedScale(
                  scale: hasText ? 1.0 : 0.9,
                  duration: const Duration(milliseconds: 200),
                  child: IconButton(
                    onPressed: _sendMessage,
                    icon: Icon(
                      hasText ? Icons.send_rounded : Icons.thumb_up_alt_rounded,
                      color: hasText ? const Color(0xFF184938) : const Color(0xFFFBC02D),
                      size: 26,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
