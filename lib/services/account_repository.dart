import '../models/local_account.dart';
import '../models/registration_data.dart';
import '../models/community_post.dart';
import '../models/community_comment.dart';
import 'local_account_service.dart';

class AccountRepositoryException implements Exception {
  final String message;

  const AccountRepositoryException(this.message);

  @override
  String toString() => message;
}

abstract class RegistrationAvailabilityChecker {
  Future<DuplicateAccountFields> checkDuplicateRegistrationFields({
    required String username,
    required String email,
    required String mobileNumber,
  });
}

class ContactRelationship {
  final bool iAddedThem;
  final bool theyAddedMe;
  final bool isMutual;

  const ContactRelationship({
    required this.iAddedThem,
    required this.theyAddedMe,
    required this.isMutual,
  });
}

abstract class AccountRepository {
  Future<LocalAccount?> fetchAccountById(String accountId);

  Future<List<LocalAccount>> searchUsers(String query);

  Future<List<LocalAccount>> fetchRecentUsers({int limit = 10});

  Future<LocalAccount> saveProfessionalRegistration({
    required String accountId,
    required RegistrationData data,
  });

  Future<LocalAccount> upgradeAccountRoles({
    required String accountId,
    required List<AccountRole> targetRoles,
  });

  Future<void> markFaceVerified(String accountId);

  Future<LocalAccount> uploadAvatar({
    required String accountId,
    required String filePath,
  });

  Future<void> addContact(String contactId);
  Future<void> removeContact(String contactId);
  Future<List<LocalAccount>> fetchContacts();
  Future<List<LocalAccount>> fetchMutualContacts();
  Future<bool> isContact(String contactId);
  Future<List<LocalAccount>> fetchIncomingRequests();
  Future<bool> isAddedBy(String userId);
  Future<ContactRelationship> getContactRelationship(String userId);

  // Communities
  Future<String> createCommunity({
    required String name,
    required String description,
    required String type,
    required bool isMature,
    required List<String> topics,
  });

  Future<void> joinCommunity(String communityId);
  Future<void> leaveCommunity(String communityId);
  Future<void> deleteCommunity(String communityId);
  Future<void> requestCommunityAccess(String communityId);
  Future<String?> getCommunityChatRoomId(String communityId);
  Future<void> joinCommunityChat(String communityId);
  Future<List<Map<String, dynamic>>> fetchCommunities();
  Future<List<Map<String, dynamic>>> fetchJoinedCommunities();
  Future<List<Map<String, dynamic>>> fetchSuggestedCommunities();

  Future<List<CommunityPost>> fetchHomeFeed({int limit = 20, int offset = 0});
  Future<List<CommunityPost>> fetchCommunityPosts({
    required String communityId,
    int limit = 20,
    int offset = 0,
  });
  Future<void> createPost({
    String? communityId,
    required String title,
    String? bodyText,
    String? imagePath,
    String postType = 'text',
    String? linkUrl,
    List<String>? pollOptions,
  });
  Future<void> toggleUpvote(String postId);
  Future<void> castPollVote(String postId, int optionIndex);
  Future<void> deletePost(String postId);
  Future<void> reportPost(String postId, String reason);

  // Comments
  Future<List<CommunityComment>> fetchPostComments(String postId);
  Future<void> createComment({
    required String postId,
    String? parentId,
    required String bodyText,
  });
  Future<void> deleteComment(String commentId);
  Future<void> reportComment(String commentId, String reason);
}
