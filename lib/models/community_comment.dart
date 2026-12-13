class CommunityComment {
  final String id;
  final String postId;
  final String authorId;
  final String authorName;
  final String? authorAvatarUrl;
  final String? parentId;
  final String bodyText;
  final DateTime createdAt;
  final List<CommunityComment> replies;

  CommunityComment({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.authorName,
    this.authorAvatarUrl,
    this.parentId,
    required this.bodyText,
    required this.createdAt,
    this.replies = const [],
  });

  factory CommunityComment.fromJson(Map<String, dynamic> json) {
    return CommunityComment(
      id: json['id'],
      postId: json['post_id'],
      authorId: json['author_id'],
      authorName: json['author_name'] ?? 'Unknown',
      authorAvatarUrl: json['author_avatar_url'],
      parentId: json['parent_id'],
      bodyText: json['body_text'],
      createdAt: DateTime.parse(json['created_at']),
      replies: [],
    );
  }

  CommunityComment copyWith({
    List<CommunityComment>? replies,
  }) {
    return CommunityComment(
      id: id,
      postId: postId,
      authorId: authorId,
      authorName: authorName,
      authorAvatarUrl: authorAvatarUrl,
      parentId: parentId,
      bodyText: bodyText,
      createdAt: createdAt,
      replies: replies ?? this.replies,
    );
  }
}
