import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ridewise/models/chat_models.dart';
import 'package:ridewise/models/local_account.dart';
import 'package:ridewise/services/chat_service.dart';
import 'package:ridewise/services/account_repository.dart';

class SupabaseChatService implements ChatService {
  final SupabaseClient client;
  LocalAccount? _currentUser;
  AccountRepository? _accountRepository;
  String? _activeRoomId;

  SupabaseChatService({
    required this.client,
    this._accountRepository,
  });

  @override
  LocalAccount? get currentUser => _currentUser;

  @override
  AccountRepository? get accountRepository => _accountRepository;

  @override
  void setAccountRepository(AccountRepository repo) {
    _accountRepository = repo;
  }

  final StreamController<List<ChatRoom>> _chatRoomsController =
      StreamController<List<ChatRoom>>.broadcast();

  @override
  Stream<List<ChatRoom>> get chatRoomsStream => _chatRoomsController.stream;

  RealtimeChannel? _roomsChannel;
  RealtimeChannel? _messagesChannel;
  RealtimeChannel? _participantsChannel;
  RealtimeChannel? _profilesChannel;
  Timer? _heartbeatTimer;
  final Map<String, ChatRoom> _rooms = {};
  final Map<String, List<ChatMessage>> _messagesCache = {};
  final Map<String, StreamController<List<ChatMessage>>>
      _messageStreamControllers = {};
  final Map<String, StreamController<Set<String>>> _typingStreamControllers = {};
  final Map<String, Set<String>> _typingUsers = {};
  bool _isFetchingRooms = false;
  bool _needsRefetch = false;

  @override
  Stream<List<ChatMessage>> getMessagesStream(String roomId) {
    if (!_messageStreamControllers.containsKey(roomId)) {
      _messageStreamControllers[roomId] =
          StreamController<List<ChatMessage>>.broadcast();
      _fetchInitialMessages(roomId);
    } else {
      final cached = _messagesCache[roomId];
      if (cached != null) {
        Timer.run(() {
          final controller = _messageStreamControllers[roomId];
          if (controller != null && !controller.isClosed) {
            controller.add(List<ChatMessage>.from(cached));
          }
        });
      }
    }
    return _messageStreamControllers[roomId]!.stream;
  }

  Future<void> _fetchInitialMessages(String roomId) async {
    _messagesCache[roomId] ??= [];
    
    try {
      final msgs = await fetchMessages(roomId);
      
      final List<ChatMessage> currentCache = _messagesCache[roomId]!;
      final existingIds = currentCache.map((m) => m.id).toSet();
      
      bool addedAny = false;
      for (final m in msgs) {
        if (!existingIds.contains(m.id)) {
          currentCache.add(m);
          addedAny = true;
        }
      }
      
      if (addedAny) {
        currentCache.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      }
      
      final controller = _messageStreamControllers[roomId];
      if (controller != null && !controller.isClosed) {
        controller.add(List<ChatMessage>.from(currentCache));
      }
    } catch (e) {
      debugPrint('Error fetching initial messages for room $roomId: $e');
    }
  }

  @override
  List<ChatRoom> get chatRooms => _rooms.values.toList()
    ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));

  @override
  void setCurrentUser(LocalAccount? user) {
    if (_currentUser?.id != user?.id) {
      _currentUser = user;
      _clearLocalData();

      if (user != null) {
        _fetchInitialRooms(user.id);
        _subscribeToData(user.id);
      }
    }
  }

  void _clearLocalData() {
    _rooms.clear();
    _messagesCache.clear();
    _roomsChannel?.unsubscribe();
    _messagesChannel?.unsubscribe();
    _participantsChannel?.unsubscribe();
    _profilesChannel?.unsubscribe();
    _heartbeatTimer?.cancel();
    
    for (final channel in _presenceChannels.values) {
      channel.unsubscribe();
    }
    _presenceChannels.clear();

    for (final controller in _messageStreamControllers.values) {
      controller.close();
    }
    _messageStreamControllers.clear();
    for (final controller in _typingStreamControllers.values) {
      controller.close();
    }
    _typingStreamControllers.clear();
    _typingUsers.clear();
    _notify();
  }

  @override
  void clearData() {
    setCurrentUser(null);
  }

  Future<void> _fetchInitialRooms(String userId) async {
    if (_isFetchingRooms) {
      _needsRefetch = true;
      return;
    }
    _isFetchingRooms = true;
    _needsRefetch = false;

    try {
      // 1. Fetch rooms where the user is a participant
      final response = await client
          .from('chat_participants')
          .select('room_id, chat_rooms(*)')
          .eq('user_id', userId);

      final List<dynamic> data = response;
      if (data.isEmpty) {
        _rooms.clear();
        _notify();
        return;
      }

      final List<String> roomIds =
          data.map((item) => item['room_id'].toString()).toList();

      // 2. Fetch other participants for these rooms to get metadata (names, avatars)
      final othersResponse = await client
          .from('chat_participants')
          .select('room_id, profiles(*)')
          .inFilter('room_id', roomIds)
          .neq('user_id', userId);

      final List<dynamic> othersData = othersResponse;
      final Map<String, ChatParticipant> participantMap = {};
      
      for (final item in othersData) {
        final rId = item['room_id'].toString();
        final profileData = item['profiles'];
        if (profileData != null) {
          final profileMap = profileData is List ? (profileData.isNotEmpty ? profileData.first : null) : profileData;
          if (profileMap != null) {
            // Store a representative participant (fine for 1-on-1, arbitrary for groups)
            participantMap[rId] = ChatParticipant.fromJson(
                Map<String, dynamic>.from(profileMap as Map));
          }
        }
      }

      // 3. Optimized unread counts: fetch all unread messages for these rooms in one query
      final Map<String, int> unreadCounts = {};
      final unreadResponse = await client
          .from('messages')
          .select('room_id')
          .eq('is_read', false)
          .neq('sender_id', userId)
          .inFilter('room_id', roomIds);
      
      final List<dynamic> unreadData = unreadResponse;
      for (final item in unreadData) {
        final rid = item['room_id'].toString();
        unreadCounts[rid] = (unreadCounts[rid] ?? 0) + 1;
      }

      // 4. Parallelize last message fetching for each room
      final Map<String, ChatMessage?> lastMessages = {};
      final List<Future<void>> detailFutures = roomIds.map((roomId) async {
        try {
          final res = await client
              .from('messages')
              .select()
              .eq('room_id', roomId)
              .order('created_at', ascending: false)
              .limit(1)
              .maybeSingle();
          if (res != null) {
            lastMessages[roomId] = ChatMessage.fromJson(res);
          }
        } catch (e) {
          debugPrint('Error fetching last message for room $roomId: $e');
        }
      }).toList();

      await Future.wait(detailFutures);

      // 5. Construct the final ChatRoom objects and track current IDs to remove old ones
      final Set<String> currentRoomIds = {};
      for (final item in data) {
        final roomDataList = _toSafeList(item['chat_rooms']);
        if (roomDataList.isEmpty || roomDataList.first is! Map) continue;
        final roomData = Map<String, dynamic>.from(roomDataList.first as Map);

        final String roomId = roomData['id'].toString();
        currentRoomIds.add(roomId);
        final bool isGroup = roomData['is_group'] as bool? ?? false;
        
        // Find other participant, or create a placeholder if missing
        ChatParticipant? otherParticipant = participantMap[roomId];
        
        if (otherParticipant == null) {
          otherParticipant = isGroup 
              ? ChatParticipant(id: 'group', username: 'Group Chat')
              : ChatParticipant(id: 'unknown', username: 'User', firstName: 'Unknown');
        }

        _rooms[roomId] = ChatRoom(
          id: roomId,
          name: roomData['name'] as String?,
          isGroup: isGroup,
          lastMessageAt: roomData['last_message_at'] != null
              ? DateTime.parse(roomData['last_message_at'].toString())
              : (lastMessages[roomId]?.createdAt ?? 
                 (roomData['created_at'] != null 
                    ? DateTime.parse(roomData['created_at'].toString()) 
                    : DateTime.now())),
          otherParticipant: otherParticipant,
          lastMessage: lastMessages[roomId],
          unreadCount: unreadCounts[roomId] ?? 0,
          communityId: roomData['community_id']?.toString(),
        );
      }
      
      // Remove rooms that the user is no longer a participant of
      _rooms.removeWhere((id, _) => !currentRoomIds.contains(id));
      
      debugPrint('Fetched ${_rooms.length} chat rooms');
      _notify();
    } catch (e) {
      debugPrint('Error fetching initial rooms: $e');
    } finally {
      _isFetchingRooms = false;
      if (_needsRefetch) {
        _needsRefetch = false;
        _fetchInitialRooms(userId);
      }
    }
  }

  List<dynamic> _toSafeList(dynamic value) {
    if (value == null) return [];
    if (value is List) return value;
    return [value];
  }

  void _subscribeToData(String userId) {
    _startPresenceHeartbeat();

    _roomsChannel = client
        .channel('public:chat_rooms')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_rooms',
          callback: (payload) {
            _handleRoomChange(payload, userId);
          },
        )
        .subscribe();

    _participantsChannel = client
        .channel('public:chat_participants')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_participants',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            if (payload.eventType == PostgresChangeEvent.delete) {
              final roomId = (payload.oldRecord['room_id'] ?? payload.newRecord['room_id'])?.toString();
              if (roomId != null) {
                _rooms.remove(roomId);
                _notify();
              }
            } else {
              _fetchInitialRooms(userId);
            }
          },
        )
        .subscribe();

    _messagesChannel = client
        .channel('public:messages')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (payload) async {
            if (payload.newRecord.isEmpty) return;
            try {
              final ChatMessage newMessage =
                  ChatMessage.fromJson(payload.newRecord);

              if (!_rooms.containsKey(newMessage.roomId)) {
                await _fetchInitialRooms(userId);
              }
              _handleNewIncomingMessage(newMessage);
            } catch (e) {
              debugPrint('Error handling realtime message: $e');
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'messages',
          callback: (payload) {
            _handleMessageUpdate(payload.newRecord);
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'messages',
          callback: (payload) {
            final roomId = (payload.oldRecord['room_id'] ?? payload.newRecord['room_id'])?.toString();
            final messageId = (payload.oldRecord['id'] ?? payload.newRecord['id'])?.toString();
            if (roomId != null && messageId != null) {
              _handleMessageDelete(roomId, messageId);
            }
          },
        )
        .subscribe();

    _profilesChannel = client
        .channel('public:profiles')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'profiles',
          callback: (payload) {
            _handleProfileChange(payload.newRecord);
          },
        )
        .subscribe();
  }

  void _startPresenceHeartbeat() {
    _heartbeatTimer?.cancel();
    _updatePresence(); // Initial update
    _heartbeatTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      _updatePresence();
    });
  }

  Future<void> _updatePresence() async {
    try {
      await client.rpc('update_user_presence');
    } catch (e) {
      debugPrint('Error updating presence: $e');
    }
  }

  void _handleProfileChange(Map<String, dynamic> data) {
    final String profileId = data['id'].toString();
    final DateTime? lastSeenAt = data['last_seen_at'] != null
        ? DateTime.parse(data['last_seen_at'].toString())
        : null;

    bool changed = false;
    for (final roomId in _rooms.keys) {
      final room = _rooms[roomId]!;
      if (room.otherParticipant.id == profileId) {
        if (room.otherParticipant.lastSeenAt != lastSeenAt) {
          _rooms[roomId] = room.copyWith(
            otherParticipant: room.otherParticipant.copyWith(lastSeenAt: lastSeenAt),
          );
          changed = true;
        }
      }
    }

    if (changed) {
      _notify();
    }
  }

  void _handleRoomChange(PostgresChangePayload payload, String userId) {
    final String roomId =
        (payload.newRecord['id'] ?? payload.oldRecord['id']).toString();

    if (payload.eventType == PostgresChangeEvent.insert) {
      _fetchInitialRooms(userId);
    } else if (payload.eventType == PostgresChangeEvent.update) {
      final room = _rooms[roomId];
      if (room != null) {
        _rooms[roomId] = room.copyWith(
          name: payload.newRecord['name'] as String?,
          isGroup: payload.newRecord['is_group'] as bool? ?? false,
          lastMessageAt: payload.newRecord['last_message_at'] != null
              ? DateTime.parse(payload.newRecord['last_message_at'].toString())
              : room.lastMessageAt,
          communityId: payload.newRecord['community_id']?.toString(),
        );
        _notify();
      }
    } else if (payload.eventType == PostgresChangeEvent.delete) {
      if (_rooms.containsKey(roomId)) {
        _rooms.remove(roomId);
        _notify();
      }
    }
  }

  void _handleMessageUpdate(Map<String, dynamic> data) {
    final ChatMessage updatedMsg = ChatMessage.fromJson(data);
    final String roomId = updatedMsg.roomId;
    bool changed = false;

    if (_messagesCache.containsKey(roomId)) {
      final List<ChatMessage> cachedMessages = _messagesCache[roomId]!;
      final index = cachedMessages.indexWhere((m) => m.id == updatedMsg.id);
      if (index != -1) {
        final oldMsg = cachedMessages[index];
        if (oldMsg.isRead != updatedMsg.isRead) {
          cachedMessages[index] = updatedMsg;
          changed = true;

          if (!oldMsg.isRead &&
              updatedMsg.isRead &&
              updatedMsg.senderId != _currentUser?.id) {
            final room = _rooms[roomId];
            if (room != null && room.unreadCount > 0) {
              _rooms[roomId] = room.copyWith(unreadCount: room.unreadCount - 1);
            }
          }
          _messageStreamControllers[roomId]?.add(List<ChatMessage>.from(cachedMessages));
        }
      }
    }

    final room = _rooms[roomId];
    if (room != null && room.lastMessage?.id == updatedMsg.id) {
      if (room.lastMessage?.isRead != updatedMsg.isRead) {
        _rooms[roomId] = room.copyWith(lastMessage: updatedMsg);
        changed = true;
      }
    }

    if (changed) {
      _notify();
    }
  }

  void _handleNewIncomingMessage(ChatMessage msg) {
    final bool isCurrentlyInRoom = _activeRoomId == msg.roomId;
    final bool isFromMe = msg.senderId == _currentUser?.id;

    if (isCurrentlyInRoom && !isFromMe) {
      markAsRead(msg.roomId);
    }

    final ChatMessage msgToStore = (isCurrentlyInRoom && !isFromMe)
        ? msg.copyWith(isRead: true)
        : msg;

    final ChatRoom? room = _rooms[msg.roomId];
    if (room != null) {
      final bool isNewMessageUnread =
          !isFromMe && !msg.isRead && !isCurrentlyInRoom;

      _rooms[msg.roomId] = room.copyWith(
        lastMessageAt: msg.createdAt,
        lastMessage: msgToStore,
        unreadCount:
            isNewMessageUnread ? room.unreadCount + 1 : room.unreadCount,
      );
    }

    _messagesCache[msg.roomId] ??= [];
    final List<ChatMessage> cachedMessages = _messagesCache[msg.roomId]!;
    
    if (cachedMessages.any((m) => m.id == msg.id)) return;

    cachedMessages.removeWhere((m) =>
        m.id.startsWith('temp_') &&
        m.content == msg.content &&
        m.senderId == msg.senderId);

    cachedMessages.insert(0, msgToStore);
    cachedMessages.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    
    _messageStreamControllers[msg.roomId]?.add(List<ChatMessage>.from(cachedMessages));

    _notify();
  }

  void _handleMessageDelete(String roomId, String messageId) async {
    // Update local cache
    if (_messagesCache.containsKey(roomId)) {
      _messagesCache[roomId]!.removeWhere((m) => m.id == messageId);
      _messageStreamControllers[roomId]
          ?.add(List<ChatMessage>.from(_messagesCache[roomId]!));
    }

    // If it was the last message, refresh the room metadata
    final room = _rooms[roomId];
    if (room?.lastMessage?.id == messageId) {
      try {
        final newLastMsg = await client
            .from('messages')
            .select()
            .eq('room_id', roomId)
            .order('created_at', ascending: false)
            .limit(1)
            .maybeSingle();
        
        if (newLastMsg != null) {
          _rooms[roomId] = room!.copyWith(lastMessage: ChatMessage.fromJson(newLastMsg));
        } else {
          _rooms[roomId] = room!.copyWith(lastMessage: null);
        }
        _notify();
      } catch (e) {
        debugPrint('Error refreshing last message after delete: $e');
      }
    }
  }

  @override
  Future<String> getOrCreate1on1Chat(String otherUserId) async {
    try {
      final response = await client.rpc('get_or_create_1on1_chat', params: {
        'other_user_id': otherUserId,
      });

      final String roomId = response.toString();
      if (!_rooms.containsKey(roomId)) {
        if (_currentUser != null) {
          _fetchInitialRooms(_currentUser!.id);
        }
      }
      return roomId;
    } catch (e) {
      debugPrint('Error in getOrCreate1on1Chat: $e');
      rethrow;
    }
  }

  @override
  Future<String> createGroupChat(String name, List<String> participantIds, {String? communityId}) async {
    try {
      final response = await client.rpc('create_group_chat', params: {
        'group_name': name,
        'participant_ids': participantIds,
        'p_community_id': communityId,
      });

      final String roomId = response.toString();
      if (!_rooms.containsKey(roomId)) {
        if (_currentUser != null) {
          _fetchInitialRooms(_currentUser!.id);
        }
      }
      return roomId;
    } catch (e) {
      debugPrint('Error in createGroupChat: $e');
      rethrow;
    }
  }

  @override
  Future<void> addUserToRoom(String roomId, String userId) async {
    try {
      await client.rpc('add_user_to_room', params: {
        'p_room_id': roomId,
        'p_user_id': userId,
      });
      
      // If we are currently in this room's context or just added someone, 
      // we might want to refresh metadata, but usually RLS handles visibility.
      // The room will appear for the other user via their own realtime subscription.
    } catch (e) {
      debugPrint('Error in addUserToRoom: $e');
      rethrow;
    }
  }

  @override
  Future<void> sendMessage(String roomId, String content,
      {String type = 'text', String? filePath}) async {
    final String? myId = _currentUser?.id;
    if (myId == null) {
      debugPrint('Cannot send message: No current user');
      return;
    }

    String finalContent = content;
    
    // Handle image upload if filePath is provided
    if (type == 'image' && filePath != null) {
      try {
        final file = File(filePath);
        final extension = filePath.split('.').last;
        final fileName = '${DateTime.now().millisecondsSinceEpoch}.$extension';
        final storagePath = '$myId/$roomId/$fileName';
        
        await client.storage.from('chat-attachments').upload(
          storagePath,
          file,
          fileOptions: const FileOptions(cacheControl: '3600', upsert: false),
        );
        
        finalContent = client.storage.from('chat-attachments').getPublicUrl(storagePath);
      } catch (e) {
        debugPrint('Error uploading chat image: $e');
        rethrow;
      }
    }

    final optimisticMsg = ChatMessage(
      id: 'temp_${DateTime.now().millisecondsSinceEpoch}',
      roomId: roomId,
      senderId: myId,
      content: finalContent,
      messageType: type,
      isRead: true, // Optimistically marked as read for the sender
      createdAt: DateTime.now(),
    );

    final room = _rooms[roomId];
    if (room != null) {
      _rooms[roomId] = room.copyWith(
        lastMessageAt: DateTime.now(),
        lastMessage: optimisticMsg,
      );
    }

    _messagesCache[roomId] ??= [];
    _messagesCache[roomId]!.insert(0, optimisticMsg);
    _messageStreamControllers[roomId]
        ?.add(List<ChatMessage>.from(_messagesCache[roomId]!));

    _notify();

    try {
      final Map<String, dynamic> msgData = {
        'room_id': roomId,
        'sender_id': myId,
        'content': finalContent, // Use finalContent (which might be the URL)
        'message_type': type,
        'is_read': false,
      };

      await client.from('messages').insert(msgData);
    } catch (e) {
      debugPrint('Error sending message: $e');
      if (_messagesCache.containsKey(roomId)) {
        _messagesCache[roomId]!.removeWhere((m) => m.id == optimisticMsg.id);
        _messageStreamControllers[roomId]
            ?.add(List<ChatMessage>.from(_messagesCache[roomId]!));
      }
      
      // Restore room state on failure if possible
      _notify();
      rethrow;
    }
  }

  @override
  Future<void> deleteMessage(String roomId, String messageId) async {
    final myId = _currentUser?.id;
    if (myId == null) return;

    try {
      // Supabase RLS will enforce that only the sender can delete
      await client
          .from('messages')
          .delete()
          .eq('id', messageId)
          .eq('sender_id', myId);
      
      // Update local cache
      if (_messagesCache.containsKey(roomId)) {
        _messagesCache[roomId]!.removeWhere((m) => m.id == messageId);
        _messageStreamControllers[roomId]
            ?.add(List<ChatMessage>.from(_messagesCache[roomId]!));
      }

      // If it was the last message, we might want to refresh the room
      final room = _rooms[roomId];
      if (room?.lastMessage?.id == messageId) {
        // Fetch new last message
        final newLastMsg = await client
            .from('messages')
            .select()
            .eq('room_id', roomId)
            .order('created_at', ascending: false)
            .limit(1)
            .maybeSingle();
        
        if (newLastMsg != null) {
          _rooms[roomId] = room!.copyWith(lastMessage: ChatMessage.fromJson(newLastMsg));
        } else {
          _rooms[roomId] = room!.copyWith(lastMessage: null);
        }
        _notify();
      }
    } catch (e) {
      debugPrint('Error deleting message: $e');
      rethrow;
    }
  }

  @override
  void markAsRead(String roomId) {
    final String? myId = _currentUser?.id;
    if (myId == null) return;

    final room = _rooms[roomId];
    if (room != null && room.unreadCount == 0) {
      final lastMsg = room.lastMessage;
      if (lastMsg == null || lastMsg.senderId == myId || lastMsg.isRead) {
        return;
      }
    }

    client
        .from('messages')
        .update({'is_read': true})
        .eq('room_id', roomId)
        .neq('sender_id', myId)
        .eq('is_read', false)
        .then((_) {
      final updatedRoom = _rooms[roomId];
      if (updatedRoom != null && updatedRoom.unreadCount > 0) {
        _rooms[roomId] = updatedRoom.copyWith(unreadCount: 0);
        _notify();
      }
    }).catchError((dynamic e) {
      debugPrint('Error marking as read: $e');
    });
  }

  @override
  void setActiveRoom(String? roomId) {
    _activeRoomId = roomId;
    if (roomId != null) {
      markAsRead(roomId);
      _subscribeToRoomPresence(roomId);
    }
  }

  final Map<String, RealtimeChannel> _presenceChannels = {};

  void _subscribeToRoomPresence(String roomId) {
    final String? myId = _currentUser?.id;
    if (myId == null) return;

    if (_presenceChannels.containsKey(roomId)) return;

    final channel = client.channel('room_presence:$roomId');
    _presenceChannels[roomId] = channel;
    
    channel.onPresenceSync((_) {
      final presenceState = channel.presenceState();
      final Set<String> typing = {};
      
      for (final state in presenceState) {
        for (final presence in state.presences) {
          final map = presence.payload;
          if (map['is_typing'] == true && map['user_id'] != myId) {
            typing.add(map['user_id'].toString());
          }
        }
      }

      _typingUsers[roomId] = typing;
      _typingStreamControllers[roomId]?.add(typing);
    }).subscribe();
  }

  @override
  void setTypingStatus(String roomId, bool isTyping) {
    final String? myId = _currentUser?.id;
    if (myId == null) return;

    client.channel('room_presence:$roomId').track({
      'user_id': myId,
      'is_typing': isTyping,
    });
  }

  @override
  Stream<Set<String>> getTypingUsersStream(String roomId) {
    if (!_typingStreamControllers.containsKey(roomId)) {
      _typingStreamControllers[roomId] = StreamController<Set<String>>.broadcast();
    }
    return _typingStreamControllers[roomId]!.stream;
  }

  @override
  Future<void> refreshChatRooms() async {
    final String? myId = _currentUser?.id;
    if (myId != null) {
      await _fetchInitialRooms(myId);
    }
  }

  void _notify() {
    if (!_chatRoomsController.isClosed) {
      _chatRoomsController.add(chatRooms);
    }
  }

  Future<List<ChatMessage>> fetchMessages(String roomId) async {
    try {
      final response = await client
          .from('messages')
          .select()
          .eq('room_id', roomId)
          .order('created_at', ascending: false);

      final List<dynamic> data = response;
      return data
          .map((m) => ChatMessage.fromJson(m as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Error in fetchMessages for room $roomId: $e');
      return [];
    }
  }
}
