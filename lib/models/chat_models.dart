class ChatMessage {
  final String id;
  final String roomId;
  final String senderId;
  final String content;
  final String messageType;
  final bool isRead;
  final DateTime createdAt;

  ChatMessage({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.content,
    required this.messageType,
    required this.isRead,
    required this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id']?.toString() ?? '',
      roomId: json['room_id']?.toString() ?? '',
      senderId: json['sender_id']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      messageType: json['message_type']?.toString() ?? 'text',
      isRead: json['is_read'] ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'].toString())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'room_id': roomId,
      'sender_id': senderId,
      'content': content,
      'message_type': messageType,
    };
  }

  ChatMessage copyWith({
    String? id,
    String? roomId,
    String? senderId,
    String? content,
    String? messageType,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      roomId: roomId ?? this.roomId,
      senderId: senderId ?? this.senderId,
      content: content ?? this.content,
      messageType: messageType ?? this.messageType,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  bool isSentBy(String userId) => senderId == userId;
}

class ChatRoom {
  final String id;
  final String? name;
  final bool isGroup;
  final DateTime lastMessageAt;
  final ChatParticipant otherParticipant;
  final ChatMessage? lastMessage;
  final int unreadCount;
  final String? communityId;

  ChatRoom({
    required this.id,
    this.name,
    required this.isGroup,
    required this.lastMessageAt,
    required this.otherParticipant,
    this.lastMessage,
    this.unreadCount = 0,
    this.communityId,
  });

  ChatRoom copyWith({
    String? id,
    String? name,
    bool? isGroup,
    DateTime? lastMessageAt,
    ChatParticipant? otherParticipant,
    ChatMessage? lastMessage,
    int? unreadCount,
    String? communityId,
  }) {
    return ChatRoom(
      id: id ?? this.id,
      name: name ?? this.name,
      isGroup: isGroup ?? this.isGroup,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      otherParticipant: otherParticipant ?? this.otherParticipant,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      communityId: communityId ?? this.communityId,
    );
  }
}

class ChatParticipant {
  final String id;
  final String username;
  final String? firstName;
  final String? lastName;
  final String? avatarUrl;
  final DateTime? lastSeenAt;

  ChatParticipant({
    required this.id,
    required this.username,
    this.firstName,
    this.lastName,
    this.avatarUrl,
    this.lastSeenAt,
  });

  bool get isOnline {
    if (lastSeenAt == null) return false;
    // Consider online if seen in the last 2 minutes
    return DateTime.now().difference(lastSeenAt!).inMinutes < 2;
  }

  String get displayName => (firstName != null && firstName!.isNotEmpty && lastName != null && lastName!.isNotEmpty)
      ? '$firstName $lastName'
      : (username.isNotEmpty ? username : 'User');

  factory ChatParticipant.fromJson(Map<String, dynamic> json) {
    return ChatParticipant(
      id: json['id']?.toString() ?? '',
      username: json['username'] ?? '',
      firstName: json['first_name'],
      lastName: json['last_name'],
      avatarUrl: json['avatar_url'],
      lastSeenAt: json['last_seen_at'] != null
          ? DateTime.parse(json['last_seen_at'].toString())
          : null,
    );
  }

  ChatParticipant copyWith({
    String? id,
    String? username,
    String? firstName,
    String? lastName,
    String? avatarUrl,
    DateTime? lastSeenAt,
  }) {
    return ChatParticipant(
      id: id ?? this.id,
      username: username ?? this.username,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
    );
  }
}
