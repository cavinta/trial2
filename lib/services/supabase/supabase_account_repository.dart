import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/local_account.dart';
import '../../models/professional_document.dart';
import '../../models/registration_data.dart';
import '../../models/community_post.dart';
import '../../models/community_comment.dart';
import '../../utils/philippine_phone_utils.dart';
import '../account_repository.dart';
import '../local_account_service.dart';
import '../chat_service.dart';
import 'supabase_error_mapper.dart';

class SupabaseAccountRepository
    implements RegistrationAvailabilityChecker, AccountRepository {
  static const String fitterDocumentsBucket = 'fitter-documents';
  static const String fullProfileSelect = '*, user_roles(role), aspirant_profiles(*), cyclist_profiles(*), bicycle_fitter_profiles(*), professional_documents(*)';

  final SupabaseClient client;

  SupabaseAccountRepository({required this.client});

  @override
  Future<DuplicateAccountFields> checkDuplicateRegistrationFields({
    required String username,
    required String email,
    required String mobileNumber,
  }) async {
    final normalizedUsername = _normalizeUsername(username);
    final trimmedEmail = email.trim().toLowerCase();
    final normalizedMobile =
        PhilippinePhoneUtils.normalizeForStorage(mobileNumber);

    try {
      final raw = await client.rpc(
        'check_registration_availability',
        params: {
          'p_username': normalizedUsername,
          'p_email': trimmedEmail,
          'p_mobile': normalizedMobile,
        },
      );

      final map = raw is Map<String, dynamic>
          ? raw
          : (raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{});

      final usernameTaken = map['username_taken'] == true;
      final emailTaken = map['email_taken'] == true;
      final mobileTaken = map['mobile_taken'] == true;

      return DuplicateAccountFields(
        usernameError: usernameTaken
            ? 'That username is already registered. Please choose another.'
            : null,
        emailError: emailTaken
            ? 'An account with this email address already exists.'
            : null,
        mobileNumberError: mobileTaken
            ? 'An account with this mobile number already exists.'
            : null,
      );
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } on SocketException {
      throw const AccountRepositoryException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<LocalAccount?> fetchAccountById(String accountId) async {
    if (accountId.trim().isEmpty) return null;

    try {
      final data = await client
          .from('profiles')
          .select(fullProfileSelect)
          .eq('id', accountId)
          .maybeSingle();

      if (data == null) return null;

      return _mapProfileToAccount(data);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } on SocketException {
      throw const AccountRepositoryException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<LocalAccount>> searchUsers(String query) async {
    if (query.trim().isEmpty) return [];

    try {
      final currentUserId = client.auth.currentUser?.id;
      
      var profileQuery = client
          .from('profiles')
          .select(fullProfileSelect);
      
      if (currentUserId != null) {
        profileQuery = profileQuery.neq('id', currentUserId);
      }
      
      final profiles = await profileQuery
          .or('first_name.ilike.%$query%,last_name.ilike.%$query%,username.ilike.%$query%')
          .limit(20);

      return profiles.map((p) => _mapProfileToAccount(p)).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<LocalAccount>> fetchRecentUsers({int limit = 10}) async {
    try {
      final currentUserId = client.auth.currentUser?.id;
      
      var profileQuery = client
          .from('profiles')
          .select(fullProfileSelect);
      
      if (currentUserId != null) {
        profileQuery = profileQuery.neq('id', currentUserId);
      }
      
      final profiles = await profileQuery
          .order('created_at', ascending: false)
          .limit(limit);

      return profiles.map((p) => _mapProfileToAccount(p)).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  LocalAccount _mapProfileToAccount(Map<String, dynamic> data) {
    final roleRows = _toSafeList(data['user_roles']);
    final aspirantProfiles = _toSafeList(data['aspirant_profiles']);
    final cyclistProfiles = _toSafeList(data['cyclist_profiles']);
    final fitterProfiles = _toSafeList(data['bicycle_fitter_profiles']);
    final documentRows = _toSafeList(data['professional_documents']);

    return hydrateAccountFromRows(
      profile: data,
      roleRows: roleRows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      aspirantRow: aspirantProfiles.isNotEmpty && aspirantProfiles.first is Map
          ? Map<String, dynamic>.from(aspirantProfiles.first as Map)
          : null,
      cyclistRow: cyclistProfiles.isNotEmpty && cyclistProfiles.first is Map
          ? Map<String, dynamic>.from(cyclistProfiles.first as Map)
          : null,
      fitterRow: fitterProfiles.isNotEmpty && fitterProfiles.first is Map
          ? Map<String, dynamic>.from(fitterProfiles.first as Map)
          : null,
      documentRows: documentRows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }

  /// Exposed for testing purposes to verify hydration robustness
  LocalAccount mapProfileToAccountForTesting(Map<String, dynamic> data) {
    return _mapProfileToAccount(data);
  }

  List<dynamic> _toSafeList(dynamic value) {
    if (value == null) return [];
    if (value is List) return value;
    return [value];
  }

  static LocalAccount hydrateAccountFromRows({
    required Map<String, dynamic> profile,
    required List<Map<String, dynamic>> roleRows,
    Map<String, dynamic>? aspirantRow,
    Map<String, dynamic>? cyclistRow,
    Map<String, dynamic>? fitterRow,
    List<Map<String, dynamic>> documentRows = const [],
  }) {
    final parsedRoles = <AccountRole>[];
    for (final row in roleRows) {
      final value = row['role'] as String?;
      if (value == null) continue;
      for (final role in AccountRole.values) {
        if (role.apiValue == value && !parsedRoles.contains(role)) {
          parsedRoles.add(role);
        }
      }
    }
    if (parsedRoles.isEmpty) {
      parsedRoles.add(AccountRole.cyclist);
    }

    final orderedRoles = <AccountRole>[
      if (parsedRoles.contains(AccountRole.aspirant)) AccountRole.aspirant,
      if (parsedRoles.contains(AccountRole.cyclist)) AccountRole.cyclist,
      if (parsedRoles.contains(AccountRole.fitter)) AccountRole.fitter,
    ];

    final createdAt =
        DateTime.tryParse(profile['created_at'] as String? ?? '') ??
            DateTime.now();

    final certs = <ProfessionalDocument>[];
    final supporting = <ProfessionalDocument>[];
    for (final doc in documentRows) {
      final model = ProfessionalDocument(
        id: doc['id']?.toString(),
        name: doc['file_name'] as String? ?? 'Document',
        storagePath: doc['storage_path'] as String?,
        mimeType: doc['mime_type'] as String?,
        sizeBytes: (doc['size_bytes'] as num?)?.toInt(),
        extension: doc['extension'] as String?,
      );
      final kind = doc['doc_kind'] as String?;
      if (kind == 'supporting') {
        supporting.add(model);
      } else {
        certs.add(model);
      }
    }

    final aspirantProfile = orderedRoles.contains(AccountRole.aspirant)
        ? AspirantProfile(
            createdAt: DateTime.tryParse(
                  aspirantRow?['created_at'] as String? ?? '',
                ) ??
                createdAt,
          )
        : null;

    final cyclistProfile = orderedRoles.contains(AccountRole.cyclist)
        ? CyclistProfile(
            createdAt: DateTime.tryParse(
                  cyclistRow?['created_at'] as String? ?? '',
                ) ??
                createdAt,
          )
        : null;

    final fitterProfile = orderedRoles.contains(AccountRole.fitter)
        ? BicycleFitterProfile(
            professionalDisplayName:
                fitterRow?['professional_display_name'] as String?,
            shopOrBusinessName: fitterRow?['shop_or_business_name'] as String?,
            businessAddress: fitterRow?['business_address'] as String?,
            yearsOfExperience: fitterRow?['years_of_experience'] as String?,
            specialization: fitterRow?['specialization'] as String?,
            certifications: certs,
            supportingDocuments: supporting,
            professionalSubmitted:
                fitterRow?['professional_submitted'] as bool? ?? false,
          )
        : null;

    return LocalAccount(
      id: profile['id'] as String? ?? '',
      roles: orderedRoles,
      firstName: profile['first_name'] as String? ?? '',
      lastName: profile['last_name'] as String? ?? '',
      username: profile['username'] as String? ?? '',
      email: profile['email'] as String? ?? '',
      mobileNumber: profile['mobile_number'] as String? ?? '',
      avatarUrl: profile['avatar_url'] as String?,
      dateOfBirth:
          DateTime.tryParse(profile['date_of_birth'] as String? ?? '') ??
              DateTime(2000, 1, 1),
      gender: profile['gender'] as String? ?? '',
      createdAt: createdAt,
      loginCount: (profile['login_count'] as num?)?.toInt() ?? 0,
      faceVerifiedAt:
          DateTime.tryParse(profile['face_verified_at'] as String? ?? ''),
      aspirantProfile: aspirantProfile,
      cyclistProfile: cyclistProfile,
      bicycleFitterProfile: fitterProfile,
      professionalDisplayName: fitterProfile?.professionalDisplayName,
      shopOrBusinessName: fitterProfile?.shopOrBusinessName,
      businessAddress: fitterProfile?.businessAddress,
      yearsOfExperience: fitterProfile?.yearsOfExperience,
      specialization: fitterProfile?.specialization,
      certifications: certs,
      supportingDocuments: supporting,
      professionalSubmitted: fitterProfile?.professionalSubmitted ?? false,
    );
  }

  @override
  Future<LocalAccount> saveProfessionalRegistration({
    required String accountId,
    required RegistrationData data,
  }) async {
    final currentUser = client.auth.currentUser;
    if (currentUser == null || currentUser.id != accountId) {
      throw const AccountRepositoryException(
        'Your session is no longer active. Please verify your email or sign in again.',
      );
    }

    final newlyUploadedPaths = <String>[];
    try {
      final uploadedCerts = await _uploadDocumentBatch(
        userId: accountId,
        kind: 'certification',
        documents: data.certifications,
        newlyUploadedPaths: newlyUploadedPaths,
      );
      final uploadedSupporting = await _uploadDocumentBatch(
        userId: accountId,
        kind: 'supporting',
        documents: data.supportingDocuments,
        newlyUploadedPaths: newlyUploadedPaths,
      );

      await client.from('bicycle_fitter_profiles').upsert({
        'user_id': accountId,
        'professional_display_name': data.professionalDisplayName.trim(),
        'shop_or_business_name': data.shopOrBusinessName.trim(),
        'business_address': data.businessAddress.trim(),
        'years_of_experience': data.yearsOfExperience,
        'specialization': data.specialization,
        'professional_submitted': true,
      });

      await client
          .from('professional_documents')
          .delete()
          .eq('user_id', accountId);

      final rowsToInsert = <Map<String, dynamic>>[
        for (final doc in uploadedCerts)
          _toDocumentRow(accountId, 'certification', doc),
        for (final doc in uploadedSupporting)
          _toDocumentRow(accountId, 'supporting', doc),
      ];

      if (rowsToInsert.isNotEmpty) {
        await client.from('professional_documents').insert(rowsToInsert);
      }

      final updated = await fetchAccountById(accountId);
      if (updated == null) {
        throw const AccountRepositoryException(
          'Could not reload your updated professional profile.',
        );
      }
      return updated;
    } on StorageException catch (e) {
      await _cleanupUploadedPaths(newlyUploadedPaths);
      throw SupabaseErrorMapper.mapStorageException(e);
    } on PostgrestException catch (e) {
      await _cleanupUploadedPaths(newlyUploadedPaths);
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } on AccountRepositoryException {
      await _cleanupUploadedPaths(newlyUploadedPaths);
      rethrow;
    } catch (e) {
      await _cleanupUploadedPaths(newlyUploadedPaths);
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<LocalAccount> upgradeAccountRoles({
    required String accountId,
    required List<AccountRole> targetRoles,
  }) async {
    if (targetRoles.isEmpty) {
      throw const AccountRepositoryException(
        'At least one account role must be selected.',
      );
    }
    final uniqueTarget = targetRoles.toSet();
    if (uniqueTarget.contains(AccountRole.aspirant) &&
        uniqueTarget.length > 1) {
      throw const AccountRepositoryException(
        'Aspirant accounts cannot be combined with Cyclist or Bicycle Fitter roles.',
      );
    }

    try {
      await client.rpc(
        'upgrade_user_roles',
        params: {
          'p_roles': uniqueTarget.map((r) => r.apiValue).toList(),
        },
      );
      final updated = await fetchAccountById(accountId);
      if (updated == null) {
        throw const AccountRepositoryException(
          'Could not reload your updated account roles.',
        );
      }
      return updated;
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> markFaceVerified(String accountId) async {
    try {
      await client
          .from('profiles')
          .update({'face_verified_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', accountId);
    } catch (_) {
      // Face verification is optional during onboarding; avoid blocking progression
      // if network fails right after local ML Kit verification.
    }
  }

  @override
  Future<LocalAccount> uploadAvatar({
    required String accountId,
    required String filePath,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const AccountRepositoryException('Avatar file not found on disk.');
    }

    try {
      final extension = filePath.split('.').last.toLowerCase();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storagePath = '$accountId/avatar_$timestamp.$extension';

      // 1. Upload to 'avatars' bucket
      await client.storage.from('avatars').upload(
            storagePath,
            file,
            fileOptions: const FileOptions(upsert: true),
          );

      // 2. Get public URL
      final avatarUrl = client.storage.from('avatars').getPublicUrl(storagePath);

      // 3. Update profile
      await client
          .from('profiles')
          .update({'avatar_url': avatarUrl})
          .eq('id', accountId);

      // 4. Return refreshed account
      final updated = await fetchAccountById(accountId);
      if (updated == null) {
        throw const AccountRepositoryException('Failed to reload account after avatar update.');
      }
      return updated;
    } on StorageException catch (e) {
      throw SupabaseErrorMapper.mapStorageException(e);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> addContact(String contactId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) {
      throw const AccountRepositoryException('You must be logged in to add contacts.');
    }

    try {
      await client.from('contacts').upsert({
        'user_id': myId,
        'contact_id': contactId,
      });
    } on PostgrestException catch (e) {
      debugPrint('PostgrestException adding contact: ${e.message} (Code: ${e.code})');
      throw AccountRepositoryException('Database error: ${e.message}');
    } catch (e) {
      debugPrint('Generic error adding contact: $e');
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> removeContact(String contactId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;

    try {
      await client
          .from('contacts')
          .delete()
          .eq('user_id', myId)
          .eq('contact_id', contactId);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<LocalAccount>> fetchContacts() async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return [];

    try {
      final response = await client
          .from('contacts')
          .select('profiles($fullProfileSelect)')
          .eq('user_id', myId);

      final List<dynamic> data = response;
      return data.map((item) {
        final profile = item['profiles'];
        return _mapProfileToAccount(Map<String, dynamic>.from(profile as Map));
      }).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<LocalAccount>> fetchMutualContacts() async {
    try {
      final response = await client.rpc('get_mutual_contacts');
      final List<dynamic> data = response;
      return data.map((item) {
        return _mapProfileToAccount(Map<String, dynamic>.from(item as Map));
      }).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<ContactRelationship> getContactRelationship(String userId) async {
    try {
      final response = await client.rpc('get_contact_relationship', params: {
        'target_user_id': userId,
      });
      return ContactRelationship(
        iAddedThem: response['i_added_them'] == true,
        theyAddedMe: response['they_added_me'] == true,
        isMutual: response['is_mutual'] == true,
      );
    } catch (e) {
      return const ContactRelationship(
        iAddedThem: false,
        theyAddedMe: false,
        isMutual: false,
      );
    }
  }

  @override
  Future<bool> isContact(String contactId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return false;

    try {
      final response = await client.rpc('is_contact', params: {
        'target_user_id': contactId,
      });
      return response == true;
    } catch (e) {
      return false;
    }
  }

  @override
  Future<List<LocalAccount>> fetchIncomingRequests() async {
    try {
      final response = await client.rpc('get_incoming_contact_requests');
      final List<dynamic> data = response;
      return data.map((item) {
        return _mapProfileToAccount(Map<String, dynamic>.from(item as Map));
      }).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<bool> isAddedBy(String userId) async {
    try {
      final response = await client.rpc('is_added_by', params: {
        'requester_id': userId,
      });
      return response == true;
    } catch (e) {
      return false;
    }
  }

  Future<List<ProfessionalDocument>> _uploadDocumentBatch({
    required String userId,
    required String kind,
    required List<ProfessionalDocument> documents,
    required List<String> newlyUploadedPaths,
  }) async {
    final result = <ProfessionalDocument>[];
    for (var i = 0; i < documents.length; i++) {
      final doc = documents[i];
      if (doc.storagePath != null && doc.storagePath!.isNotEmpty) {
        result.add(doc);
        continue;
      }

      final localPath = doc.path;
      if (localPath == null || localPath.trim().isEmpty) {
        throw AccountRepositoryException(
          'File "${doc.name}" is unavailable on disk. Please pick it again.',
        );
      }

      final file = File(localPath);
      if (!await file.exists()) {
        throw AccountRepositoryException(
          'File "${doc.name}" could not be found on this device. Please pick it again.',
        );
      }

      final sanitizedName = _sanitizeFileName(doc.name);
      final timestamp = DateTime.now().microsecondsSinceEpoch;
      final storagePath = '$userId/$kind/${timestamp}_${i}_$sanitizedName';
      final contentType = _inferMimeType(doc);

      await client.storage.from(fitterDocumentsBucket).upload(
            storagePath,
            file,
            fileOptions: FileOptions(
              contentType: contentType,
              upsert: false,
            ),
          );

      newlyUploadedPaths.add(storagePath);
      result.add(
        doc.copyWith(
          storagePath: storagePath,
          mimeType: contentType,
        ),
      );
    }
    return result;
  }

  Future<void> _cleanupUploadedPaths(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await client.storage.from(fitterDocumentsBucket).remove(paths);
    } catch (_) {
      // Best-effort cleanup.
    }
  }

  Map<String, dynamic> _toDocumentRow(
    String userId,
    String kind,
    ProfessionalDocument doc,
  ) {
    return {
      'user_id': userId,
      'doc_kind': kind,
      'file_name': doc.name,
      'storage_path': doc.storagePath ?? doc.path ?? '',
      'mime_type': doc.mimeType ?? _inferMimeType(doc),
      'size_bytes': doc.sizeBytes,
      'extension': doc.extension ?? doc.displayExtension.toLowerCase(),
    };
  }

  static String _inferMimeType(ProfessionalDocument doc) {
    switch (doc.displayExtension) {
      case 'PDF':
        return 'application/pdf';
      case 'PNG':
        return 'image/png';
      case 'JPG':
      case 'JPEG':
        return 'image/jpeg';
      case 'WEBP':
        return 'image/webp';
      case 'HEIC':
        return 'image/heic';
      default:
        return 'application/octet-stream';
    }
  }

  static String _sanitizeFileName(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return cleaned.isEmpty ? 'document' : cleaned;
  }

  static String _normalizeUsername(String raw) {
    final trimmed = raw.trim();
    return trimmed.startsWith('@') ? trimmed.substring(1) : trimmed;
  }

  @override
  Future<String> createCommunity({
    required String name,
    required String description,
    required String type,
    required bool isMature,
    required List<String> topics,
  }) async {
    try {
      final response = await client.rpc('create_community', params: {
        'p_name': name,
        'p_description': description,
        'p_type': type,
        'p_is_mature': isMature,
        'p_topics': topics,
      });

      final communityId = response.toString();

      // Automatically create a group chat for the community
      try {
        final chatService = ChatService();
        final myId = client.auth.currentUser?.id;
        if (myId != null) {
          await chatService.createGroupChat(
            name,
            [myId],
            communityId: communityId,
          );
        }
      } catch (e) {
        debugPrint('Failed to create community group chat: $e');
        // We don't throw here to avoid failing community creation if chat fails
      }

      return communityId;
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> joinCommunity(String communityId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;

    try {
      await client.from('community_members').insert({
        'community_id': communityId,
        'user_id': myId,
        'role': 'member',
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<String?> getCommunityChatRoomId(String communityId) async {
    try {
      final response = await client
          .from('chat_rooms')
          .select('id')
          .eq('community_id', communityId)
          .maybeSingle();
      return response?['id']?.toString();
    } catch (e) {
      return null;
    }
  }

  @override
  Future<void> joinCommunityChat(String communityId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;

    try {
      await client.rpc('add_user_to_community_chat', params: {
        'p_community_id': communityId,
        'p_user_id': myId,
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> leaveCommunity(String communityId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;

    try {
      // 1. Find the community chat room ID
      final chatRoomId = await getCommunityChatRoomId(communityId);

      // 2. Remove from community members
      await client
          .from('community_members')
          .delete()
          .eq('community_id', communityId)
          .eq('user_id', myId);

      // 3. Remove from chat room participants if it exists
      if (chatRoomId != null) {
        await client
            .from('chat_participants')
            .delete()
            .eq('room_id', chatRoomId)
            .eq('user_id', myId);
      }
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> deleteCommunity(String communityId) async {
    try {
      final myId = client.auth.currentUser?.id;
      if (myId == null) {
        throw const AccountRepositoryException('User must be logged in to delete a community.');
      }

      try {
        await client.rpc('delete_community', params: {
          'p_community_id': communityId,
        });
      } on PostgrestException catch (rpcError) {
        final code = rpcError.code ?? '';
        final msg = rpcError.message.toLowerCase();
        if (code == '42883' || code == 'P0001' || msg.contains('could not find the function') || msg.contains('delete_community')) {
          await client.from('communities').delete().eq('id', communityId);
        } else {
          rethrow;
        }
      }
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> requestCommunityAccess(String communityId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;

    try {
      await client.from('community_requests').insert({
        'community_id': communityId,
        'user_id': myId,
        'status': 'pending',
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }


  @override
  Future<List<Map<String, dynamic>>> fetchJoinedCommunities() async {
    try {
      final myId = client.auth.currentUser?.id;
      if (myId == null) return [];

      final response = await client
          .from('community_members')
          .select('communities(*)')
          .eq('user_id', myId);

      final List<dynamic> data = response;
      return data.map((item) {
        return Map<String, dynamic>.from(item['communities'] as Map);
      }).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchSuggestedCommunities() async {
    try {
      final myId = client.auth.currentUser?.id;

      // 1. Fetch IDs of communities the user is already in
      List<String> joinedIds = [];
      if (myId != null) {
        final joinedResponse = await client
            .from('community_members')
            .select('community_id')
            .eq('user_id', myId);
        joinedIds = (joinedResponse as List)
            .map((e) => e['community_id'] as String)
            .toList();
      }

      // 2. Query communities NOT in that list
      var query = client.from('communities').select('*');
      if (joinedIds.isNotEmpty) {
        query = query.not('id', 'in', joinedIds);
      }

      // 3. Limit and order by newest or could be randomized
      final response =
          await query.order('created_at', ascending: false).limit(10);

      final List<dynamic> data = response;
      return data
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchCommunities() async {
    try {
      final myId = client.auth.currentUser?.id;
      
      // 1. Fetch all public/restricted communities
      final communitiesResponse = await client
          .from('communities')
          .select('*')
          .order('name', ascending: true);
      
      final List<dynamic> communitiesData = communitiesResponse;
      final communities = communitiesData
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();

      // 2. If logged in, fetch the IDs of communities the user is a member of
      if (myId != null) {
        final joinedResponse = await client
            .from('community_members')
            .select('community_id')
            .eq('user_id', myId);
        
        final joinedIds = (joinedResponse as List)
            .map((e) => e['community_id'] as String)
            .toSet();
        
        for (var community in communities) {
          community['isJoined'] = joinedIds.contains(community['id']);
        }
      }

      return communities;
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<CommunityPost>> fetchHomeFeed({int limit = 20, int offset = 0}) async {
    try {
      final response = await client.rpc('get_home_feed', params: {
        'p_limit': limit,
        'p_offset': offset,
      });

      final List<dynamic> data = response;
      return data.map((item) => CommunityPost.fromJson(Map<String, dynamic>.from(item as Map))).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<CommunityPost>> fetchCommunityPosts({
    required String communityId,
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      // We can use the same RPC but filtered by community_id, 
      // or we need a new RPC. Since get_home_feed currently returns all posts 
      // globally (it doesn't actually filter by joined communities in the SQL yet),
      // we'll add a community_id filter to the query or use a dedicated RPC.
      // For now, let's create a dedicated query to ensure we get exactly what we want.
      
      final response = await client.rpc('get_community_posts', params: {
        'p_community_id': communityId,
        'p_limit': limit,
        'p_offset': offset,
      });

      final List<dynamic> data = response;
      return data.map((item) => CommunityPost.fromJson(Map<String, dynamic>.from(item as Map))).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> createPost({
    String? communityId,
    required String title,
    String? bodyText,
    String? imagePath,
    String postType = 'text',
    String? linkUrl,
    List<String>? pollOptions,
  }) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;

    String? imageUrl;

    try {
      if (imagePath != null) {
        final file = File(imagePath);
        if (await file.exists()) {
          final extension = imagePath.split('.').last.toLowerCase();
          final isVideo = ['mp4', 'mov', 'avi', 'mkv'].contains(extension);
          final timestamp = DateTime.now().millisecondsSinceEpoch;
          final storagePath = '$myId/post_$timestamp.$extension';

          await client.storage.from('community-attachments').upload(
                storagePath,
                file,
                fileOptions: const FileOptions(upsert: true),
              );

          imageUrl = client.storage
              .from('community-attachments')
              .getPublicUrl(storagePath);
          
          if (isVideo && postType == 'text') {
            postType = 'video';
          } else if (!isVideo && postType == 'text') {
            postType = 'photo';
          }
        }
      }

      await client.from('posts').insert({
        'community_id': communityId,
        'author_id': myId,
        'title': title,
        'body_text': bodyText,
        'image_url': imageUrl,
        'post_type': postType,
        'link_url': linkUrl,
        'poll_options': pollOptions,
      });
    } on StorageException catch (e) {
      throw SupabaseErrorMapper.mapStorageException(e);
    } on PostgrestException catch (e) {
      if (e.code == '22P02' && e.message.contains('uuid')) {
        throw const AccountRepositoryException(
          'Invalid community identifier. Please try selecting the community again.',
        );
      }
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> toggleUpvote(String postId) async {
    try {
      await client.rpc('toggle_post_upvote', params: {
        'p_post_id': postId,
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> castPollVote(String postId, int optionIndex) async {
    try {
      await client.rpc('cast_poll_vote', params: {
        'p_post_id': postId,
        'p_option_index': optionIndex,
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> deletePost(String postId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;
    try {
      await client.from('posts').delete().eq('id', postId).eq('author_id', myId);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> reportPost(String postId, String reason) async {
    final myId = client.auth.currentUser?.id;
    try {
      await client.from('reports').insert({
        'reporter_id': myId,
        'target_id': postId,
        'target_type': 'post',
        'reason': reason,
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<List<CommunityComment>> fetchPostComments(String postId) async {
    try {
      final response = await client.rpc('get_post_comments', params: {
        'p_post_id': postId,
      });

      final List<dynamic> data = response;
      final allComments = data
          .map((item) => CommunityComment.fromJson(
              Map<String, dynamic>.from(item as Map)))
          .toList();

      // Build tree with support for arbitrary nesting
      final Map<String, List<CommunityComment>> childrenMap = {};
      final List<CommunityComment> roots = [];

      for (var comment in allComments) {
        if (comment.parentId == null) {
          roots.add(comment);
        } else {
          childrenMap.putIfAbsent(comment.parentId!, () => []).add(comment);
        }
      }

      CommunityComment buildTree(CommunityComment parent) {
        final children = childrenMap[parent.id];
        if (children == null || children.isEmpty) {
          return parent;
        }
        return parent.copyWith(
          replies: children.map((c) => buildTree(c)).toList(),
        );
      }

      return roots.map((r) => buildTree(r)).toList();
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> createComment({
    required String postId,
    String? parentId,
    required String bodyText,
  }) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;

    try {
      await client.from('comments').insert({
        'post_id': postId,
        'author_id': myId,
        'parent_id': parentId,
        'body_text': bodyText,
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> deleteComment(String commentId) async {
    final myId = client.auth.currentUser?.id;
    if (myId == null) return;
    try {
      await client.from('comments').delete().eq('id', commentId).eq('author_id', myId);
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }

  @override
  Future<void> reportComment(String commentId, String reason) async {
    final myId = client.auth.currentUser?.id;
    try {
      await client.from('reports').insert({
        'reporter_id': myId,
        'target_id': commentId,
        'target_type': 'comment',
        'reason': reason,
      });
    } on PostgrestException catch (e) {
      throw SupabaseErrorMapper.mapPostgrestException(e);
    } catch (e) {
      throw AccountRepositoryException(SupabaseErrorMapper.mapGenericError(e));
    }
  }
}
