import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/community_post.dart';
import '../../services/account_repository.dart';
import '../../services/supabase/supabase_account_repository.dart';
import 'discover_communities_view.dart';
import 'start_community_wizard.dart';
import 'create_post_view.dart';
import 'post_comments_view.dart';
import 'video_post_player.dart';

class HomeFeedPost {
  final String id;
  final String communityName;
  final String author;
  final String timeAgo;
  final String title;
  final String? bodyText;
  final bool hasImage;
  int upvotes;
  int commentsCount;
  bool isJoined;
  bool isUpvoted;

  HomeFeedPost({
    required this.id,
    required this.communityName,
    required this.author,
    required this.timeAgo,
    required this.title,
    this.bodyText,
    this.hasImage = false,
    required this.upvotes,
    required this.commentsCount,
    this.isJoined = true,
    this.isUpvoted = false,
  });
}

class HomeFeedView extends StatefulWidget {
  final List<CreatedCommunityData> userCommunities;
  final VoidCallback onOpenDrawer;
  final VoidCallback onDiscoverCommunitiesTap;
  final VoidCallback onStartCommunityTap;
  final ValueChanged<CommunityModel>? onCommunityTap;
  final VoidCallback? onCommunityJoinedChanged;

  const HomeFeedView({
    super.key,
    this.userCommunities = const [],
    required this.onOpenDrawer,
    required this.onDiscoverCommunitiesTap,
    required this.onStartCommunityTap,
    this.onCommunityTap,
    this.onCommunityJoinedChanged,
  });

  @override
  State<HomeFeedView> createState() => _HomeFeedViewState();
}

class _HomeFeedViewState extends State<HomeFeedView> {
  List<CommunityPost> _feedPosts = [];
  bool _isLoading = true;
  String? _errorMessage;
  List<CommunityModel> _suggestedCommunities = [];
  RealtimeChannel? _feedChannel;

  @override
  void initState() {
    super.initState();
    _loadFeed();
    _loadSuggested();
    _setupRealtime();
  }

  @override
  void dispose() {
    _feedChannel?.unsubscribe();
    super.dispose();
  }

  void _setupRealtime() {
    AccountRepository? repo;
    try {
      repo = context.read<AccountRepository>();
    } catch (_) {
      repo = null;
    }
    if (repo is SupabaseAccountRepository) {
      _feedChannel = repo.client
          .channel('public:posts')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'posts',
            callback: (payload) {
              _loadFeed(showLoading: false);
            },
          )
          .subscribe();
    }
  }

  Future<void> _loadSuggested() async {
    try {
      AccountRepository? repo;
      try {
        repo = context.read<AccountRepository>();
      } catch (_) {
        repo = null;
      }
      if (repo == null) return;

      final communities = await repo.fetchSuggestedCommunities();
      if (mounted) {
        setState(() {
          _suggestedCommunities = communities.map((c) {
            final rawTopics = (c['topics'] as List?)?.map((e) => e.toString()).toList() ?? ['Cycling'];
            return CommunityModel(
              id: c['id'],
              creatorId: c['creator_id'] as String?,
              name: 'c/${c['name']}',
              description: c['description'] ?? '',
              category: rawTopics.firstOrNull ?? 'Cycling',
              topics: rawTopics,
              stats: 'Join to see', // Could fetch member count if needed
              avatarText: c['name'][0].toUpperCase(),
              avatarBgColor: const Color(0xFF184938),
              icon: Icons.groups_rounded,
              type: c['type'] as String? ?? 'Public',
              isMature: c['is_mature'] == true,
            );
          }).toList();
        });
      }
    } catch (e) {
      // Silently fail suggested communities
    }
  }

  Future<void> _loadFeed({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      AccountRepository? repo;
      try {
        repo = context.read<AccountRepository>();
      } catch (_) {
        repo = null;
      }

      if (repo == null) {
        if (mounted) {
          setState(() {
            _feedPosts = [];
            _isLoading = false;
          });
        }
        return;
      }

      final posts = await repo.fetchHomeFeed();
      if (mounted) {
        setState(() {
          _feedPosts = posts;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          if (showLoading || _feedPosts.isEmpty) {
            _errorMessage = 'Failed to load feed. Tap to retry.';
          }
        });
      }
    }
  }

  bool get _hasJoinedOrCreated =>
      widget.userCommunities.isNotEmpty ||
      _feedPosts.isNotEmpty;

  void _showCreatePostSheet() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CreatePostView(
          userCommunities: widget.userCommunities,
          onClose: () => Navigator.of(context).pop(),
          onPostCreated: (postData) async {
            final repo = context.read<AccountRepository>();
            try {
              await repo.createPost(
                communityId: postData['communityId'],
                title: postData['title'],
                bodyText: postData['bodyText'],
                imagePath: postData['imagePath'],
                postType: postData['postType'] ?? 'text',
                linkUrl: postData['linkUrl'],
                pollOptions: postData['pollOptions'],
              );

              if (!mounted) return;

              Navigator.of(context).pop();
              _loadFeed();

              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Post published to ${postData['communityName']}!',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                  backgroundColor: const Color(0xFF184938),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              );
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Failed to publish post')),
                );
              }
            }
          },
        ),
      ),
    );
  }

  void _openPostComments(CommunityPost post) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => PostCommentsView(
          postId: post.id,
          communityId: post.communityId,
          communityName: post.communityName,
          authorUsername: post.authorUsername,
          author: post.authorName,
          timeAgo: _getTimeAgo(post.createdAt),
          title: post.title,
          bodyText: post.bodyText,
          imageUrl: post.imageUrl,
          postType: post.postType,
          linkUrl: post.linkUrl,
          pollOptions: post.pollOptions,
          pollResults: post.pollResults,
          userPollVote: post.userPollVote,
          initialUpvotes: post.upvotes,
          initialIsUpvoted: post.isUpvoted,
          initialCommentsCount: post.commentsCount,
          onBack: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  String _getTimeAgo(DateTime dateTime) {
    final difference = DateTime.now().difference(dateTime);
    if (difference.inDays > 0) return '${difference.inDays}d';
    if (difference.inHours > 0) return '${difference.inHours}h';
    if (difference.inMinutes > 0) return '${difference.inMinutes}m';
    return 'Just now';
  }

  Future<void> _toggleUpvote(CommunityPost post) async {
    final repo = context.read<AccountRepository>();
    final originalState = post.isUpvoted;
    final originalUpvotes = post.upvotes;

    setState(() {
      if (post.isUpvoted) {
        post.isUpvoted = false;
        post.upvotes--;
      } else {
        post.isUpvoted = true;
        post.upvotes++;
      }
    });

    try {
      await repo.toggleUpvote(post.id);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        post.isUpvoted = originalState;
        post.upvotes = originalUpvotes;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to update upvote')),
      );
    }
  }

  Future<void> _toggleJoinSuggested(CommunityModel community) async {
    final originalJoinedState = community.isJoined;
    setState(() {
      community.isJoined = !community.isJoined;
    });

    final repo = context.read<AccountRepository>();
    try {
      if (community.isJoined) {
        await repo.joinCommunity(community.id);
      } else {
        await repo.leaveCommunity(community.id);
      }
      widget.onCommunityJoinedChanged?.call();

      if (!mounted) return;

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            community.isJoined
                ? 'Joined ${community.name}'
                : 'Left ${community.name}',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: community.isJoined
              ? const Color(0xFF184938)
              : const Color(0xFF5E7065),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        community.isJoined = originalJoinedState;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to update community membership')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Column(
          children: [
            // Top Search Bar (with Hamburger Menu, Logo.png, Search RideWise & 🔍 icon)
            _buildRideWiseSearchBar(),

            // Main Feed Content
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _errorMessage != null
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(_errorMessage!),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: _loadFeed,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadFeed,
                          child: SingleChildScrollView(
                            child: _hasJoinedOrCreated
                                ? _buildPopulatedFeed()
                                : _buildEmptyFeed(),
                          ),
                        ),
            ),
          ],
        ),

        // Floating New Post Button
        Positioned(
          right: 20.0,
          bottom: 20.0,
          child: FloatingActionButton.extended(
            onPressed: _showCreatePostSheet,
            backgroundColor: const Color(0xFF184938),
            foregroundColor: Colors.white,
            elevation: 4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24.0),
            ),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: Text(
              'New post',
              style: GoogleFonts.manrope(
                fontSize: 14.0,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRideWiseSearchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
      color: const Color(0xFFF7F9F6),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(
              Icons.menu_rounded,
              color: Color(0xFF152C22),
              size: 24,
            ),
            onPressed: widget.onOpenDrawer,
            tooltip: 'Open Menu',
          ),
          const SizedBox(width: 8.0),
          Expanded(
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24.0),
                border: Border.all(color: const Color(0xFFE4ECE5)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x06000000),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12.0),
                    child: Image.asset(
                      'assets/icon/Logo.png',
                      width: 22,
                      height: 22,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Container(
                        width: 22,
                        height: 22,
                        decoration: const BoxDecoration(
                          color: Color(0xFF184938),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.directions_bike_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: Text(
                      'Search RideWise',
                      style: GoogleFonts.inter(
                        fontSize: 13.0,
                        color: const Color(0xFF75877C),
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.search_rounded,
                    color: Color(0xFF8A998E),
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyFeed() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
      child: Column(
        children: [
          const SizedBox(height: 12.0),

          // Empty state circular bicycle badge
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: Color(0xFFEEF5EF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.directions_bike_rounded,
              size: 40,
              color: Color(0xFF184938),
            ),
          ),
          const SizedBox(height: 20.0),

          Text(
            'Your feed is empty',
            style: GoogleFonts.manrope(
              fontSize: 20.0,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF152C22),
            ),
          ),
          const SizedBox(height: 8.0),

          Text(
            'Join a community to see posts from riders who share your interests.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13.0,
              color: const Color(0xFF5E7065),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24.0),

          // Action Buttons
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: widget.onDiscoverCommunitiesTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF184938),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14.0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.0),
                ),
              ),
              child: Text(
                'Discover communities',
                style: GoogleFonts.manrope(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12.0),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: widget.onStartCommunityTap,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(
                'Start a community',
                style: GoogleFonts.manrope(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF184938),
                side: const BorderSide(color: Color(0xFFE5EBE6)),
                padding: const EdgeInsets.symmetric(vertical: 14.0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.0),
                ),
              ),
            ),
          ),
          if (_suggestedCommunities.isNotEmpty) ...[
            const SizedBox(height: 36.0),
            _buildSuggestedCommunitiesSection(),
          ],
        ],
      ),
    );
  }

  Widget _buildPopulatedFeed() {
    final bool hasSuggested = _suggestedCommunities.isNotEmpty;

    return Column(
      children: [
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _feedPosts.length,
          separatorBuilder: (context, index) {
            if (hasSuggested && index == 1) {
              return Column(
                children: [
                  const SizedBox(height: 16.0),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: _buildSuggestedCommunitiesSection(),
                  ),
                  const SizedBox(height: 16.0),
                ],
              );
            }
            return const SizedBox(height: 12.0);
          },
          itemBuilder: (context, index) {
            return _buildFeedPostCard(_feedPosts[index]);
          },
        ),
        if (hasSuggested && _feedPosts.length < 2) ...[
          const SizedBox(height: 16.0),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: _buildSuggestedCommunitiesSection(),
          ),
        ],
        const SizedBox(height: 80.0),
      ],
    );
  }

  Widget _buildSuggestedCommunitiesSection() {
    if (_suggestedCommunities.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Suggested communities',
          style: GoogleFonts.manrope(
            fontSize: 15.0,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF152C22),
          ),
        ),
        const SizedBox(height: 12.0),
        SizedBox(
          height: 160,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _suggestedCommunities.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12.0),
            itemBuilder: (context, index) {
              final c = _suggestedCommunities[index];
              return _buildSuggestedCommunityCard(c);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSuggestedCommunityCard(CommunityModel c) {
    return GestureDetector(
      onTap: () => widget.onCommunityTap?.call(c),
      child: Container(
        width: 150,
        padding: const EdgeInsets.all(14.0),
        decoration: BoxDecoration(
          color: const Color(0xFFFAFCFA),
          borderRadius: BorderRadius.circular(16.0),
          border: Border.all(color: const Color(0xFFE5EBE6)),
        ),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: c.avatarBgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                c.icon ?? Icons.groups_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(height: 8.0),
            Text(
              c.name,
              style: GoogleFonts.manrope(
                fontSize: 13.0,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF152C22),
              ),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              c.stats,
              style: GoogleFonts.inter(
                fontSize: 10.0,
                color: const Color(0xFF75877C),
              ),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 30,
              child: ElevatedButton(
                onPressed: () => _toggleJoinSuggested(c),
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.isJoined
                      ? const Color(0xFFEEF5EF)
                      : const Color(0xFF184938),
                  foregroundColor: c.isJoined
                      ? const Color(0xFF184938)
                      : Colors.white,
                  elevation: 0,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16.0),
                  ),
                ),
                child: Text(
                  c.isJoined ? 'Joined' : 'Join',
                  style: GoogleFonts.inter(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostOptions(CommunityPost post) {
    final myId = (context.read<AccountRepository>() as SupabaseAccountRepository).client.auth.currentUser?.id;
    final isAuthor = post.authorId == myId;

    return PopupMenuButton<String>(
      icon: const Icon(
        Icons.more_vert_rounded,
        size: 18,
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
                'Delete Post?',
                style: GoogleFonts.manrope(fontWeight: FontWeight.w800),
              ),
              content: const Text(
                'Are you sure you want to delete this post? This action cannot be undone.',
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
              await repo.deletePost(post.id);
              if (mounted) _loadFeed();
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Failed to delete post')),
                );
              }
            }
          }
        } else if (value == 'report') {
          final reason = await showDialog<String>(
            context: context,
            builder: (context) => SimpleDialog(
              title: Text(
                'Report Post',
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
              await repo.reportPost(post.id, reason);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('Post reported. Thank you for keeping RideWise safe.'),
                    backgroundColor: const Color(0xFF184938),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Failed to report post')),
                );
              }
            }
          }
        }
      },
    );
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

  Future<void> _castPollVote(CommunityPost post, int index) async {
    final repo = context.read<AccountRepository>();
    try {
      await repo.castPollVote(post.id, index);
      _loadFeed(showLoading: false);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to cast vote')),
        );
      }
    }
  }

  Widget _buildPollCard(CommunityPost post) {
    final options = post.pollOptions ?? [];
    final results = post.pollResults ?? {};
    final hasVoted = post.userPollVote != null;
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
            final isSelected = post.userPollVote == index;

            return Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: GestureDetector(
                onTap: hasVoted ? null : () => _castPollVote(post, index),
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

  String _getPostSourceLabel(CommunityPost post) {
    final bool isCommunity = post.communityId.isNotEmpty &&
        post.communityName.trim().toLowerCase() != 'public feed' &&
        post.communityName.trim().isNotEmpty;

    if (isCommunity) {
      final name = post.communityName.startsWith('c/')
          ? post.communityName
          : 'c/${post.communityName}';
      return name;
    } else {
      final username = post.authorUsername.startsWith('u/')
          ? post.authorUsername
          : 'u/${post.authorUsername.isNotEmpty ? post.authorUsername : post.authorName}';
      return username;
    }
  }

  Widget _buildFeedPostCard(CommunityPost post) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE5EBE6), width: 1.0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Post Header
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                  color: Color(0xFF184938),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.directions_bike_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8.0),
              Text(
                _getPostSourceLabel(post),
                style: GoogleFonts.manrope(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF152C22),
                ),
              ),
              Text(
                ' · ${_getTimeAgo(post.createdAt)}',
                style: GoogleFonts.inter(
                  fontSize: 11.0,
                  color: const Color(0xFF75877C),
                ),
              ),
              const Spacer(),
              _buildPostOptions(post),
            ],
          ),
          const SizedBox(height: 10.0),

          // Title
          Text(
            post.title,
            style: GoogleFonts.manrope(
              fontSize: 15.0,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF152C22),
              height: 1.35,
            ),
          ),

          if (post.bodyText != null) ...[
            const SizedBox(height: 6.0),
            Text(
              post.bodyText!,
              style: GoogleFonts.inter(
                fontSize: 13.0,
                color: const Color(0xFF5E7065),
                height: 1.4,
              ),
            ),
          ],

          if (post.imageUrl != null) ...[
            const SizedBox(height: 12.0),
            Container(
              height: 250.0,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF152C22),
                borderRadius: BorderRadius.circular(14.0),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14.0),
                child: post.postType == 'video'
                    ? VideoPostPlayer(videoUrl: post.imageUrl!)
                    : Image.network(
                        post.imageUrl!,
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
          ],

          if (post.postType == 'link' && post.linkUrl != null) ...[
            const SizedBox(height: 12.0),
            _buildLinkPreview(post.linkUrl!),
          ],

          if (post.postType == 'poll' && post.pollOptions != null) ...[
            const SizedBox(height: 12.0),
            _buildPollCard(post),
          ],

          const SizedBox(height: 14.0),

          // Upvote & Comment Actions
          Row(
            children: [
              GestureDetector(
                onTap: () => _toggleUpvote(post),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12.0,
                    vertical: 6.0,
                  ),
                  decoration: BoxDecoration(
                    color: post.isUpvoted
                        ? const Color(0xFFEEF5EF)
                        : const Color(0xFFFAFCFA),
                    borderRadius: BorderRadius.circular(20.0),
                    border: Border.all(
                      color: post.isUpvoted
                          ? const Color(0xFF86CE90)
                          : const Color(0xFFE5EBE6),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.arrow_upward_rounded,
                        size: 14,
                        color: post.isUpvoted
                            ? const Color(0xFF184938)
                            : const Color(0xFF5E7065),
                      ),
                      const SizedBox(width: 4.0),
                      Text(
                        '${post.upvotes}',
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w700,
                          color: post.isUpvoted
                              ? const Color(0xFF184938)
                              : const Color(0xFF152C22),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10.0),

              GestureDetector(
                onTap: () => _openPostComments(post),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12.0,
                    vertical: 6.0,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAFCFA),
                    borderRadius: BorderRadius.circular(20.0),
                    border: Border.all(color: const Color(0xFFE5EBE6)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 14,
                        color: Color(0xFF5E7065),
                      ),
                      const SizedBox(width: 4.0),
                      Text(
                        '${post.commentsCount}',
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF152C22),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
