class CommunityPost {
  final String id;
  final String communityId;
  final String communityName;
  final String authorId;
  final String authorName;
  final String authorUsername;
  final String title;
  final String? bodyText;
  final String? imageUrl;
  final String postType;
  final String? linkUrl;
  final List<String>? pollOptions;
  final Map<int, int>? pollResults;
  final int? userPollVote;
  final DateTime createdAt;
  int upvotes;
  int commentsCount;
  bool isUpvoted;
  bool isJoined;

  CommunityPost({
    required this.id,
    required this.communityId,
    required this.communityName,
    required this.authorId,
    required this.authorName,
    required this.authorUsername,
    required this.title,
    this.bodyText,
    this.imageUrl,
    this.postType = 'text',
    this.linkUrl,
    this.pollOptions,
    this.pollResults,
    this.userPollVote,
    required this.createdAt,
    this.upvotes = 0,
    this.commentsCount = 0,
    this.isUpvoted = false,
    this.isJoined = false,
  });

  factory CommunityPost.fromJson(Map<String, dynamic> json) {
    final community = json['communities'] as Map<String, dynamic>?;
    final author = json['profiles'] as Map<String, dynamic>?;

    return CommunityPost(
      id: json['id'],
      communityId: json['community_id'] ?? '',
      communityName: community?['name'] ?? json['community_name'] ?? 'Unknown',
      authorId: json['author_id'],
      authorName: author != null
          ? '${author['first_name']} ${author['last_name']}'
          : (json['author_name'] ?? 'Unknown'),
      authorUsername:
          author?['username'] ?? json['author_username'] ?? 'unknown',
      title: json['title'],
      bodyText: json['body_text'],
      imageUrl: json['image_url'],
      postType: json['post_type'] ?? 'text',
      linkUrl: json['link_url'],
      pollOptions: json['poll_options'] != null
          ? List<String>.from(json['poll_options'])
          : null,
      pollResults: json['poll_results'] != null
          ? (json['poll_results'] as Map).map(
              (k, v) => MapEntry(int.parse(k.toString()), int.parse(v.toString())))
          : null,
      userPollVote: json['user_poll_vote'],
      createdAt: DateTime.parse(json['created_at']),
      upvotes: json['upvotes_count'] ?? 0,
      commentsCount: json['comments_count'] ?? 0,
      isUpvoted: json['user_has_upvoted'] ?? false,
      isJoined: json['user_is_member'] ?? false,
    );
  }
}
