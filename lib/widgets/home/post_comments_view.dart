import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/community_comment.dart';
import '../../models/community_post.dart';
import '../../services/account_repository.dart';
import '../../services/supabase/supabase_account_repository.dart';
import 'video_post_player.dart';
import 'community_detail_view.dart';
import 'discover_communities_view.dart';

class CommentModel {
  final String id;
  final String author;
  final String timeAgo;
  final String text;
  int upvotes;
  bool isUpvoted;
  final List<CommentModel> replies;
  bool isCollapsed;

  CommentModel({
    required this.id,
    required this.author,
    required this.timeAgo,
    required this.text,
    required this.upvotes,
    this.isUpvoted = false,
    List<CommentModel>? replies,
    this.isCollapsed = false,
  }) : replies = replies ?? [];
}

class PostCommentsView extends StatefulWidget {
  final String postId;
  final String communityId;
  final String communityName;
  final String authorUsername;
  final String author;
  final String timeAgo;
  final String title;
  final String? bodyText;
  final String? imageUrl;
  final String postType;
  final String? linkUrl;
  final List<String>? pollOptions;
  final Map<int, int>? pollResults;
  final int? userPollVote;
  final int initialUpvotes;
  final bool initialIsUpvoted;
  final int initialCommentsCount;
  final String currentUserHandle;
  final VoidCallback onBack;

  const PostCommentsView({
    super.key,
    required this.postId,
    this.communityId = '',
    required this.communityName,
    this.authorUsername = '',
    required this.author,
    required this.timeAgo,
    required this.title,
    this.bodyText,
    this.imageUrl,
    this.postType = 'text',
    this.linkUrl,
    this.pollOptions,
    this.pollResults,
    this.userPollVote,
    required this.initialUpvotes,
    this.initialIsUpvoted = false,
    required this.initialCommentsCount,
    this.currentUserHandle = 'spokes_and_coffee',
    required this.onBack,
  });

  @override
  State<PostCommentsView> createState() => _PostCommentsViewState();
}

class _PostCommentsViewState extends State<PostCommentsView> {
  String get _postSourceLabel {
    final bool isCommunity = widget.communityId.isNotEmpty &&
        widget.communityName.trim().toLowerCase() != 'public feed' &&
        widget.communityName.trim().isNotEmpty;

    if (isCommunity) {
      final name = widget.communityName.startsWith('c/')
          ? widget.communityName
          : 'c/${widget.communityName}';
      return name;
    } else {
      final username = widget.authorUsername.startsWith('u/')
          ? widget.authorUsername
          : 'u/${widget.authorUsername.isNotEmpty ? widget.authorUsername : widget.author}';
      return username;
    }
  }

  Future<void> _navigateToCommunity() async {
    if (!_postSourceLabel.startsWith('c/')) return;

    AccountRepository? repo;
    try {
      repo = context.read<AccountRepository>();
    } catch (_) {
      repo = null;
    }

    try {
      if (repo != null) {
        final communities = await repo.fetchCommunities();
        final match = communities.firstWhere(
          (c) => c['id'] == widget.communityId || 
                 c['name'] == _postSourceLabel || 
                 c['name'] == _postSourceLabel.replaceFirst('c/', ''),
          orElse: () => <String, dynamic>{},
        );

        if (match.isNotEmpty && mounted) {
          final name = match['name'] as String;
          final rawTopics = (match['topics'] as List?)?.map((e) => e.toString()).toList() ?? ['General'];
          final communityModel = CommunityModel(
            id: match['id'] as String,
            creatorId: match['creator_id'] as String?,
            name: name.startsWith('c/') ? name : 'c/$name',
            description: match['description'] as String? ?? '',
            category: rawTopics.firstOrNull ?? 'General',
            topics: rawTopics,
            stats: '${match['type'] ?? 'Public'} · ${match['is_mature'] == true ? '18+' : 'All ages'}',
            avatarText: name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'C',
            avatarBgColor: const Color(0xFF184938),
            type: match['type'] as String? ?? 'Public',
            isMature: match['is_mature'] == true,
            isJoined: match['isJoined'] == true,
          );

          if (!mounted) return;
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => CommunityDetailView(
                community: communityModel,
                onBack: () => Navigator.of(context).pop(),
              ),
            ),
          );
          return;
        }
      }
    } catch (_) {}

    if (!mounted) return;
    final fallbackModel = CommunityModel(
      id: widget.communityId.isNotEmpty ? widget.communityId : 'unknown_community',
      name: _postSourceLabel,
      description: 'Community page',
      category: 'General',
      topics: ['General'],
      stats: 'Public',
      avatarText: _postSourceLabel.replaceFirst('c/', '')[0].toUpperCase(),
      avatarBgColor: const Color(0xFF184938),
      type: 'Public',
      isJoined: true,
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CommunityDetailView(
          community: fallbackModel,
          onBack: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  late int _upvotesCount = widget.initialUpvotes;
  late Map<int, int>? _pollResults = widget.pollResults;
  late int? _userPollVote = widget.userPollVote;
  late bool _isUpvoted = widget.initialIsUpvoted;
  String _selectedSort = 'Best';
  bool _isLoading = true;
  List<CommunityComment> _comments = [];
  RealtimeChannel? _commentsChannel;

  final TextEditingController _commentController = TextEditingController();
  final FocusNode _commentFocusNode = FocusNode();
  CommunityComment? _replyingToComment;

  @override
  void initState() {
    super.initState();
    _loadComments();
    _setupRealtime();
  }

  @override
  void dispose() {
    _commentsChannel?.unsubscribe();
    super.dispose();
  }

  void _setupRealtime() {
    final repo = context.read<AccountRepository>();
    if (repo is SupabaseAccountRepository) {
      // Listen for post changes to update polls and upvotes
      repo.client
          .channel('public:posts:${widget.postId}')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'posts',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: widget.postId,
            ),
            callback: (payload) {
              final updatedPost = CommunityPost.fromJson(payload.newRecord);
              if (mounted) {
                setState(() {
                  _upvotesCount = updatedPost.upvotes;
                  _pollResults = updatedPost.pollResults;
                  _userPollVote = updatedPost.userPollVote;
                });
              }
            },
          )
          .subscribe();

      _commentsChannel = repo.client
          .channel('public:comments:${widget.postId}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'comments',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'post_id',
              value: widget.postId,
            ),
            callback: (payload) {
              _loadComments(showLoading: false);
            },
          )
          .subscribe();
    }
  }

  Future<void> _loadComments({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final repo = context.read<AccountRepository>();
      final comments = await repo.fetchPostComments(widget.postId);
      if (mounted) {
        setState(() {
          _comments = comments;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        if (showLoading) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to load comments')),
          );
        }
      }
    }
  }

  int _countComments(List<CommunityComment> list) {
    int count = 0;
    for (var c in list) {
      count++;
      count += _countComments(c.replies);
    }
    return count;
  }

  int get _totalCommentsCount => _countComments(_comments);

  void _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    final repo = context.read<AccountRepository>();
    final parentId = _replyingToComment?.id;

    try {
      await repo.createComment(
        postId: widget.postId,
        parentId: parentId,
        bodyText: text,
      );

      if (!mounted) return;

      _commentController.clear();
      setState(() {
        _replyingToComment = null;
      });
      FocusScope.of(context).unfocus();

      _loadComments();

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Comment posted!',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: const Color(0xFF184938),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to post comment')),
        );
      }
    }
  }

  void _startReplyTo(CommunityComment comment) {
    setState(() {
      _replyingToComment = comment;
    });
    _commentFocusNode.requestFocus();
  }

  String _getTimeAgo(DateTime dateTime) {
    final difference = DateTime.now().difference(dateTime);
    if (difference.inDays > 0) return '${difference.inDays}d';
    if (difference.inHours > 0) return '${difference.inHours}h';
    if (difference.inMinutes > 0) return '${difference.inMinutes}m';
    return 'Just now';
  }

  Color _getAvatarColor(String name) {
    final colors = [
      const Color(0xFF184938),
      const Color(0xFF2E6B52),
      const Color(0xFF1E523F),
      const Color(0xFF3B725A),
      const Color(0xFF4C856C),
    ];
    return colors[name.hashCode.abs() % colors.length];
  }

  void _togglePostUpvote() async {
    final repo = context.read<AccountRepository>();
    final originalState = _isUpvoted;
    final originalUpvotes = _upvotesCount;

    setState(() {
      if (_isUpvoted) {
        _isUpvoted = false;
        _upvotesCount--;
      } else {
        _isUpvoted = true;
        _upvotesCount++;
      }
    });

    try {
      await repo.toggleUpvote(widget.postId);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isUpvoted = originalState;
        _upvotesCount = originalUpvotes;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to update upvote')),
      );
    }
  }

  Future<void> _launchURL(String urlString) async {
    final Uri url = Uri.parse(urlString);
    try {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not launch link')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid link URL')),
        );
      }
    }
  }

  Widget _buildLinkPreview(String url) {
    return GestureDetector(
      onTap: () => _launchURL(url),
      child: Container(
        padding: const EdgeInsets.all(12.0),
        decoration: BoxDecoration(
          color: const Color(0xFFFAFCFA),
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(color: const Color(0xFFE5EBE6)),
        ),
        child: Row(
          children: [
            const Icon(Icons.link_rounded, color: Color(0xFF184938), size: 20),
            const SizedBox(width: 10.0),
            Expanded(
              child: Text(
                url,
                style: GoogleFonts.inter(
                  fontSize: 13.0,
                  color: const Color(0xFF184938),
                  decoration: TextDecoration.underline,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.open_in_new_rounded,
                color: Color(0xFF8A998E), size: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _castPollVote(int index) async {
    final repo = context.read<AccountRepository>();
    try {
      await repo.castPollVote(widget.postId, index);
      // Real-time listener will update the UI
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to cast vote')),
        );
      }
    }
  }

  Widget _buildPollCard(List<String> options) {
    final results = _pollResults ?? {};
    final hasVoted = _userPollVote != null;
    final totalVotes = results.values.fold<int>(0, (sum, val) => sum + val);

    return Container(
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFCFA),
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: const Color(0xFFE5EBE6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'POLL',
                style: GoogleFonts.manrope(
                  fontSize: 10.0,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: const Color(0xFF75877C),
                ),
              ),
              if (hasVoted)
                Text(
                  '$totalVotes votes',
                  style: GoogleFonts.inter(
                    fontSize: 10.0,
                    color: const Color(0xFF75877C),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10.0),
          ...List.generate(options.length, (index) {
            final option = options[index];
            final voteCount = results[index] ?? 0;
            final percent = totalVotes > 0 ? (voteCount / totalVotes) : 0.0;
            final isSelected = _userPollVote == index;

            return Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: GestureDetector(
                onTap: hasVoted ? null : () => _castPollVote(index),
                child: Container(
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF184938)
                          : const Color(0xFFE5EBE6),
                    ),
                  ),
                  child: Stack(
                    children: [
                      if (hasVoted)
                        FractionallySizedBox(
                          widthFactor: percent,
                          child: Container(
                            height: 40,
                            color: isSelected
                                ? const Color(0xFF184938).withOpacity(0.1)
                                : const Color(0xFFE5EBE6).withOpacity(0.3),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14.0, vertical: 10.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                option,
                                style: GoogleFonts.inter(
                                  fontSize: 13.0,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: const Color(0xFF152C22),
                                ),
                              ),
                            ),
                            if (hasVoted)
                              Text(
                                '${(percent * 100).toStringAsFixed(0)}%',
                                style: GoogleFonts.inter(
                                  fontSize: 12.0,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF184938),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 4.0),
          Text(
            hasVoted ? 'You voted' : 'Vote to see results',
            style: GoogleFonts.inter(
              fontSize: 11.0,
              color: const Color(0xFF75877C),
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leadingWidth: 54,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: Center(
            child: GestureDetector(
              onTap: widget.onBack,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFE5EBE6)),
                ),
                child: const Icon(
                  Icons.arrow_back_rounded,
                  size: 18,
                  color: Color(0xFF152C22),
                ),
              ),
            ),
          ),
        ),
        title: Center(
          child: GestureDetector(
            onTap: _postSourceLabel.startsWith('c/') ? _navigateToCommunity : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 6.0),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20.0),
                border: Border.all(color: const Color(0xFFE5EBE6)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      color: Color(0xFF184938),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        _postSourceLabel.isNotEmpty
                            ? _postSourceLabel.replaceAll('c/', '').replaceAll('u/', '')[0].toUpperCase()
                            : 'C',
                        style: GoogleFonts.manrope(
                          fontSize: 10.0,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Text(
                    _postSourceLabel,
                    style: GoogleFonts.manrope(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF152C22),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFE5EBE6)),
              ),
              child: const Icon(
                Icons.more_horiz_rounded,
                size: 20,
                color: Color(0xFF152C22),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Scrollable Comments Body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Author & Time
                  Text(
                    '${widget.author} · ${widget.timeAgo}',
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      color: const Color(0xFF75877C),
                    ),
                  ),
                  const SizedBox(height: 8.0),

                  // Post Title
                  Text(
                    widget.title,
                    style: GoogleFonts.manrope(
                      fontSize: 20.0,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF152C22),
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 10.0),

                  // Body Text if present
                  if (widget.bodyText != null) ...[
                    Text(
                      widget.bodyText!,
                      style: GoogleFonts.inter(
                        fontSize: 14.0,
                        color: const Color(0xFF5E7065),
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 14.0),
                  ],

                  // Image preview if present
                  if (widget.imageUrl != null) ...[
                    Container(
                      height: 250,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFF152C22),
                        borderRadius: BorderRadius.circular(16.0),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16.0),
                        child: widget.postType == 'video'
                            ? VideoPostPlayer(videoUrl: widget.imageUrl!)
                            : Image.network(
                                widget.imageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Center(
                                  child: Icon(
                                    Icons.pedal_bike_rounded,
                                    size: 48,
                                    color: Color(0xFF86CE90),
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 14.0),
                  ],

                  if (widget.postType == 'link' && widget.linkUrl != null) ...[
                    _buildLinkPreview(widget.linkUrl!),
                    const SizedBox(height: 14.0),
                  ],

                  if (widget.postType == 'poll' && widget.pollOptions != null) ...[
                    _buildPollCard(widget.pollOptions!),
                    const SizedBox(height: 14.0),
                  ],

                  // Post Action Badges Row (Upvote, Comments Count, Share)
                  Row(
                    children: [
                      // Upvote Badge
                      GestureDetector(
                        onTap: _togglePostUpvote,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14.0,
                            vertical: 8.0,
                          ),
                          decoration: BoxDecoration(
                            color: _isUpvoted
                                ? const Color(0xFFEEF5EF)
                                : const Color(0xFFFAFCFA),
                            borderRadius: BorderRadius.circular(20.0),
                            border: Border.all(
                              color: _isUpvoted
                                  ? const Color(0xFF86CE90)
                                  : const Color(0xFFE5EBE6),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.arrow_upward_rounded,
                                size: 14,
                                color: _isUpvoted
                                    ? const Color(0xFF184938)
                                    : const Color(0xFF5E7065),
                              ),
                              const SizedBox(width: 4.0),
                              Text(
                                '$_upvotesCount',
                                style: GoogleFonts.inter(
                                  fontSize: 12.0,
                                  fontWeight: FontWeight.w700,
                                  color: _isUpvoted
                                      ? const Color(0xFF184938)
                                      : const Color(0xFF152C22),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8.0),

                      // Dynamic Comment Counter Badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14.0,
                          vertical: 8.0,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAFCFA),
                          borderRadius: BorderRadius.circular(20.0),
                          border: Border.all(color: const Color(0xFFE5EBE6)),
                        ),
                        child: Text(
                          '$_totalCommentsCount comments',
                          style: GoogleFonts.inter(
                            fontSize: 13.0,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF152C22),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8.0),

                      // Share Badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14.0,
                          vertical: 8.0,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAFCFA),
                          borderRadius: BorderRadius.circular(20.0),
                          border: Border.all(color: const Color(0xFFE5EBE6)),
                        ),
                        child: Text(
                          'Share',
                          style: GoogleFonts.inter(
                            fontSize: 13.0,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF152C22),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20.0),
                  const Divider(color: Color(0xFFE5EBE6), height: 1.0),
                  const SizedBox(height: 16.0),

                  // Comments Header & Sort Dropdown
                  Row(
                    children: [
                      Text(
                        'Comments',
                        style: GoogleFonts.manrope(
                          fontSize: 15.0,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF152C22),
                        ),
                      ),
                      const Spacer(),
                      PopupMenuButton<String>(
                        initialValue: _selectedSort,
                        onSelected: (val) {
                          setState(() {
                            _selectedSort = val;
                          });
                        },
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'Best',
                            child: Text(
                              'Best',
                              style: GoogleFonts.inter(
                                fontSize: 13.0,
                                fontWeight: _selectedSort == 'Best'
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'Top',
                            child: Text(
                              'Top',
                              style: GoogleFonts.inter(
                                fontSize: 13.0,
                                fontWeight: _selectedSort == 'Top'
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'New',
                            child: Text(
                              'New',
                              style: GoogleFonts.inter(
                                fontSize: 13.0,
                                fontWeight: _selectedSort == 'New'
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                        child: Row(
                          children: [
                            Text(
                              _selectedSort,
                              style: GoogleFonts.manrope(
                                fontSize: 13.0,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF184938),
                              ),
                            ),
                            const SizedBox(width: 2.0),
                            const Icon(
                              Icons.arrow_drop_down_rounded,
                              color: Color(0xFF184938),
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16.0),

                  // Comments Thread Tree
                  if (_isLoading)
                    const Center(child: CircularProgressIndicator())
                  else
                    ..._comments.map((comment) => _buildCommentTree(comment, depth: 0)),

                  const SizedBox(height: 40.0),
                ],
              ),
            ),
          ),

          // Replying to Indicator Banner if active
          if (_replyingToComment != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              color: const Color(0xFFEEF5EF),
              child: Row(
                children: [
                  Text(
                    'Replying to @${_replyingToComment!.authorName}',
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF184938),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _replyingToComment = null;
                      });
                    },
                    child: const Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: Color(0xFF184938),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Sticky Bottom Input Bar ("+ Join the conversation")
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Color(0xFFE5EBE6), width: 1.0),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 4.0),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFCFA),
                  borderRadius: BorderRadius.circular(24.0),
                  border: Border.all(color: const Color(0xFFE5EBE6)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.add_rounded,
                      color: Color(0xFF184938),
                      size: 20,
                    ),
                    const SizedBox(width: 8.0),
                    Expanded(
                      child: TextField(
                        controller: _commentController,
                        focusNode: _commentFocusNode,
                        style: GoogleFonts.inter(
                          fontSize: 13.0,
                          color: const Color(0xFF152C22),
                        ),
                        decoration: InputDecoration(
                          hintText: _replyingToComment != null
                              ? 'Replying to @${_replyingToComment!.authorName}...'
                              : 'Join the conversation',
                          hintStyle: GoogleFonts.inter(
                            fontSize: 13.0,
                            color: const Color(0xFF75877C),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10.0),
                        ),
                        onSubmitted: (_) => _submitComment(),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.send_rounded,
                        color: Color(0xFF184938),
                        size: 18,
                      ),
                      onPressed: _submitComment,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentOptions(CommunityComment comment) {
    final myId = (context.read<AccountRepository>() as SupabaseAccountRepository).client.auth.currentUser?.id;
    final isAuthor = comment.authorId == myId;

    return PopupMenuButton<String>(
      icon: const Icon(
        Icons.more_horiz_rounded,
        size: 16,
        color: Color(0xFF8A998E),
      ),
      itemBuilder: (context) => [
        if (isAuthor)
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                const SizedBox(width: 8),
                Text('Delete', style: GoogleFonts.inter(color: Colors.red)),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'report',
          child: Row(
            children: [
              const Icon(Icons.flag_outlined, color: Color(0xFF5E7065), size: 20),
              const SizedBox(width: 8),
              Text('Report', style: GoogleFonts.inter()),
            ],
          ),
        ),
      ],
      onSelected: (value) async {
        if (value == 'delete') {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(
                'Delete Comment?',
                style: GoogleFonts.manrope(fontWeight: FontWeight.w800),
              ),
              content: const Text(
                'Are you sure you want to delete this comment? This action cannot be undone.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.inter(color: const Color(0xFF5E7065)),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(
                    'Delete',
                    style: GoogleFonts.inter(
                      color: Colors.red,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          );

          if (confirmed == true) {
            if (!mounted) return;
            final repo = context.read<AccountRepository>();
            try {
              await repo.deleteComment(comment.id);
              if (mounted) _loadComments();
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Failed to delete comment')),
                );
              }
            }
          }
        } else if (value == 'report') {
          final reason = await showDialog<String>(
            context: context,
            builder: (context) => SimpleDialog(
              title: Text(
                'Report Comment',
                style: GoogleFonts.manrope(fontWeight: FontWeight.w800),
              ),
              children: [
                'Spam',
                'Harassment',
                'Inappropriate Content',
                'Misleading Information',
                'Other',
              ].map((r) {
                return SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, r),
                  child: Text(r, style: GoogleFonts.inter()),
                );
              }).toList(),
            ),
          );

          if (reason != null && mounted) {
            final repo = context.read<AccountRepository>();
            try {
              await repo.reportComment(comment.id, reason);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('Comment reported. Thank you for keeping RideWise safe.'),
                    backgroundColor: const Color(0xFF184938),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Failed to report comment')),
                );
              }
            }
          }
        }
      },
    );
  }

  Widget _buildCommentTree(CommunityComment comment, {required int depth}) {
    final double leftIndent = depth * 16.0;

    return Padding(
      padding: EdgeInsets.only(left: leftIndent, top: 8.0, bottom: 8.0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Vertical Thread Indentation Line for nested replies
          if (depth > 0)
            Positioned(
              left: -12,
              top: 0,
              bottom: 0,
              child: Container(
                width: 2,
                decoration: BoxDecoration(
                  color: const Color(0xFFE5EBE6),
                  borderRadius: BorderRadius.circular(1.0),
                ),
              ),
            ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Author Header Row
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: _getAvatarColor(comment.authorName),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        comment.authorName.isNotEmpty
                            ? comment.authorName[0].toUpperCase()
                            : 'U',
                        style: GoogleFonts.manrope(
                          fontSize: 11.0,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Text(
                    comment.authorName,
                    style: GoogleFonts.manrope(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF152C22),
                    ),
                  ),
                  Text(
                    ' · ${_getTimeAgo(comment.createdAt)}',
                    style: GoogleFonts.inter(
                      fontSize: 11.0,
                      color: const Color(0xFF75877C),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6.0),

              // Comment Body Text
              Text(
                comment.bodyText,
                style: GoogleFonts.inter(
                  fontSize: 13.0,
                  color: const Color(0xFF152C22),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8.0),

              // Action Bar (More, Reply, Upvotes)
              Row(
                children: [
                  _buildCommentOptions(comment),
                  const SizedBox(width: 12.0),
                  GestureDetector(
                    onTap: () => _startReplyTo(comment),
                    child: Text(
                      'Reply',
                      style: GoogleFonts.manrope(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF75877C),
                      ),
                    ),
                  ),
                ],
              ),

              // Nested Replies List
              if (comment.replies.isNotEmpty) ...[
                const SizedBox(height: 6.0),
                ...comment.replies.map(
                  (reply) => _buildCommentTree(reply, depth: depth + 1),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
