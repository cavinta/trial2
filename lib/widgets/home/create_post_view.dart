import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'discover_communities_view.dart';
import 'start_community_wizard.dart';

enum PostType { text, photo, video, link, poll }

class CreatePostView extends StatefulWidget {
  final CommunityModel? initialCommunity;
  final List<CreatedCommunityData> userCommunities;
  final VoidCallback onClose;
  final Function(Map<String, dynamic> postData) onPostCreated;

  const CreatePostView({
    super.key,
    this.initialCommunity,
    this.userCommunities = const [],
    required this.onClose,
    required this.onPostCreated,
  });

  @override
  State<CreatePostView> createState() => _CreatePostViewState();
}

class _CreatePostViewState extends State<CreatePostView> {
  CommunityModel? _selectedCommunity;
  bool _isPublicPost = false;
  bool _showCommunitySelector = false;

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();
  final TextEditingController _linkController = TextEditingController();
  final TextEditingController _searchCommunityController = TextEditingController();

  PostType _selectedPostType = PostType.text;

  // Attachment state variables
  String? _imagePath;
  bool _hasVideoAttached = false;
  bool _hasLinkAttached = false;

  // Poll state variables
  final List<TextEditingController> _pollOptionControllers = [
    TextEditingController(text: 'Option 1'),
    TextEditingController(text: 'Option 2'),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialCommunity != null) {
      _selectedCommunity = widget.initialCommunity;
      _isPublicPost = false;
    } else {
      _isPublicPost = true;
    }

    _titleController.addListener(() => setState(() {}));
    _linkController.addListener(() {
      setState(() {
        _hasLinkAttached = _linkController.text.trim().isNotEmpty;
      });
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _linkController.dispose();
    _searchCommunityController.dispose();
    for (var controller in _pollOptionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  List<CommunityModel> get _joinedCommunitiesList {
    return widget.userCommunities.map((uc) {
      final name = uc.name.startsWith('c/') ? uc.name : 'c/${uc.name}';
      final rawTopics = uc.topics.isNotEmpty ? uc.topics : ['Cycling'];
      return CommunityModel(
        id: uc.id,
        creatorId: uc.creatorId,
        name: name,
        description: uc.description,
        category: rawTopics.firstOrNull ?? 'Cycling',
        topics: rawTopics,
        stats: uc.type,
        avatarText: uc.name.isNotEmpty ? uc.name[0].toUpperCase() : 'C',
        avatarBgColor: const Color(0xFF184938),
        type: uc.type,
        isMature: uc.isMature,
        isJoined: true,
      );
    }).toList();
  }

  List<CommunityModel> get _filteredCommunities {
    final query = _searchCommunityController.text.trim().toLowerCase();
    if (query.isEmpty) return _joinedCommunitiesList;
    return _joinedCommunitiesList.where((c) {
      return c.name.toLowerCase().contains(query) ||
          c.description.toLowerCase().contains(query);
    }).toList();
  }

  bool get _canSubmit => _titleController.text.trim().isNotEmpty;

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _imagePath = image.path;
          _selectedPostType = PostType.photo;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to pick image')),
        );
      }
    }
  }

  Future<void> _pickVideo() async {
    try {
      final picker = ImagePicker();
      final XFile? video = await picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 5),
      );

      if (video != null) {
        setState(() {
          _imagePath = video.path;
          _selectedPostType = PostType.video;
          _hasVideoAttached = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to pick video')),
        );
      }
    }
  }

  void _handlePostSubmit() {
    if (!_canSubmit) return;

    final postData = {
      'title': _titleController.text.trim(),
      'bodyText': _bodyController.text.trim().isNotEmpty
          ? _bodyController.text.trim()
          : null,
      'communityName': _isPublicPost
          ? 'Public Feed'
          : (_selectedCommunity?.name ?? ''),
      'communityId': _isPublicPost ? null : _selectedCommunity?.id,
      'isPublic': _isPublicPost,
      'postType': _selectedPostType.name,
      'imagePath': (_selectedPostType == PostType.photo || _selectedPostType == PostType.video) ? _imagePath : null,
      'hasVideo': _selectedPostType == PostType.video || _hasVideoAttached,
      'hasLink': _selectedPostType == PostType.link || _hasLinkAttached,
      'linkUrl': _linkController.text.trim(),
      'pollOptions': _selectedPostType == PostType.poll
          ? _pollOptionControllers
              .map((c) => c.text.trim())
              .where((t) => t.isNotEmpty)
              .toList()
          : null,
    };

    widget.onPostCreated(postData);
  }

  @override
  Widget build(BuildContext context) {
    if (_showCommunitySelector) {
      return _buildCommunitySelectorView();
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Color(0xFF152C22)),
          onPressed: widget.onClose,
        ),
        titleSpacing: 0,
        title: GestureDetector(
          onTap: () {
            setState(() {
              _showCommunitySelector = true;
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFCFA),
              borderRadius: BorderRadius.circular(20.0),
              border: Border.all(color: const Color(0xFFE5EBE6)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isPublicPost) ...[
                  const Icon(
                    Icons.public_rounded,
                    size: 16,
                    color: Color(0xFF184938),
                  ),
                  const SizedBox(width: 6.0),
                  Text(
                    'Public Feed',
                    style: GoogleFonts.manrope(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF152C22),
                    ),
                  ),
                ] else if (_selectedCommunity != null) ...[
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: _selectedCommunity!.avatarBgColor,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        _selectedCommunity!.avatarText,
                        style: GoogleFonts.manrope(
                          fontSize: 9.0,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6.0),
                  Text(
                    _selectedCommunity!.name,
                    style: GoogleFonts.manrope(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF152C22),
                    ),
                  ),
                ] else ...[
                  Text(
                    'Select a community',
                    style: GoogleFonts.manrope(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF5E7065),
                    ),
                  ),
                ],
                const SizedBox(width: 4.0),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: Color(0xFF75877C),
                ),
              ],
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Center(
              child: ElevatedButton(
                onPressed: _canSubmit ? _handlePostSubmit : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _canSubmit
                      ? const Color(0xFF184938)
                      : const Color(0xFFE4ECE5),
                  foregroundColor:
                      _canSubmit ? Colors.white : const Color(0xFF94A198),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20.0,
                    vertical: 8.0,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20.0),
                  ),
                ),
                child: Text(
                  'Post',
                  style: GoogleFonts.manrope(
                    fontSize: 13.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sub-header Post Type Label Row
                  Row(
                    children: [
                      Text(
                        _getPostTypeLabel(),
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF75877C),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16.0),

                  // Title Input
                  TextField(
                    controller: _titleController,
                    maxLines: null,
                    style: GoogleFonts.manrope(
                      fontSize: 20.0,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF152C22),
                      height: 1.3,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Title',
                      hintStyle: GoogleFonts.manrope(
                        fontSize: 20.0,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFB0BEB5),
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const SizedBox(height: 16.0),

                  // Link URL Box (If Link selected)
                  if (_selectedPostType == PostType.link) ...[
                    _buildLinkAttachmentInput(),
                    const SizedBox(height: 16.0),
                  ],

                  // Photo Preview Box (If Photo selected)
                  if (_selectedPostType == PostType.photo) ...[
                    _buildPhotoAttachmentPreview(),
                    const SizedBox(height: 16.0),
                  ],

                  // Video Preview Box (If Video selected)
                  if (_selectedPostType == PostType.video) ...[
                    _buildVideoAttachmentPreview(),
                    const SizedBox(height: 16.0),
                  ],

                  // Poll Options Box (If Poll selected)
                  if (_selectedPostType == PostType.poll) ...[
                    _buildPollOptionsInput(),
                    const SizedBox(height: 16.0),
                  ],

                  // Body Text Input
                  TextField(
                    controller: _bodyController,
                    maxLines: null,
                    style: GoogleFonts.inter(
                      fontSize: 14.0,
                      color: const Color(0xFF152C22),
                      height: 1.5,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Body text (optional)',
                      hintStyle: GoogleFonts.inter(
                        fontSize: 14.0,
                        color: const Color(0xFF8A998E),
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const SizedBox(height: 24.0),

                  // Community Selection Helper Banner if no community selected
                  if (_selectedCommunity == null && !_isPublicPost) ...[
                    Container(
                      padding: const EdgeInsets.all(12.0),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAFCFA),
                        borderRadius: BorderRadius.circular(12.0),
                        border: Border.all(color: const Color(0xFFE5EBE6)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.bookmark_outline_rounded,
                            color: Color(0xFF184938),
                            size: 18,
                          ),
                          const SizedBox(width: 8.0),
                          Expanded(
                            child: Text(
                              'Choose a joined community or post publicly to get started.',
                              style: GoogleFonts.inter(
                                fontSize: 12.0,
                                color: const Color(0xFF5E7065),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Bottom Toolbar Bar (Link, Photo, Video, Poll)
          _buildBottomToolbar(),
        ],
      ),
    );
  }

  String _getPostTypeLabel() {
    switch (_selectedPostType) {
      case PostType.text:
        return 'Text post';
      case PostType.photo:
        return 'Photo post';
      case PostType.video:
        return 'Video post';
      case PostType.link:
        return 'Link post';
      case PostType.poll:
        return 'Poll post';
    }
  }

  Widget _buildLinkAttachmentInput() {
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
            children: [
              Text(
                'LINK',
                style: GoogleFonts.manrope(
                  fontSize: 10.0,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: const Color(0xFF75877C),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  setState(() {
                    _linkController.clear();
                    _selectedPostType = PostType.text;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(4.0),
                  decoration: const BoxDecoration(
                    color: Color(0xFFE4ECE5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: Color(0xFF152C22),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8.0),
          Row(
            children: [
              const Icon(Icons.link_rounded, size: 18, color: Color(0xFF184938)),
              const SizedBox(width: 8.0),
              Expanded(
                child: TextField(
                  controller: _linkController,
                  style: GoogleFonts.inter(
                    fontSize: 13.0,
                    color: const Color(0xFF152C22),
                  ),
                  decoration: InputDecoration(
                    hintText: 'https://sheldonbrown.com/gear-calc.html',
                    hintStyle: GoogleFonts.inter(
                      fontSize: 13.0,
                      color: const Color(0xFF8A998E),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              if (_linkController.text.isNotEmpty)
                GestureDetector(
                  onTap: () => _linkController.clear(),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Color(0xFF8A998E),
                  ),
                ),
            ],
          ),
          if (_hasLinkAttached) ...[
            const SizedBox(height: 12.0),
            Container(
              padding: const EdgeInsets.all(12.0),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF5EF),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: const Color(0xFF86CE90)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SHELDONBROWN.COM',
                    style: GoogleFonts.manrope(
                      fontSize: 9.0,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF184938),
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    'Bicycle gear calculator',
                    style: GoogleFonts.manrope(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF152C22),
                    ),
                  ),
                  Text(
                    'Compare gear combinations for your next setup.',
                    style: GoogleFonts.inter(
                      fontSize: 11.0,
                      color: const Color(0xFF5E7065),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPhotoAttachmentPreview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            Container(
              height: 220,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF184938),
                borderRadius: BorderRadius.circular(16.0),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16.0),
                child: _imagePath != null
                    ? Image.file(
                        File(_imagePath!),
                        fit: BoxFit.cover,
                      )
                    : Image.asset(
                        'assets/Post/Post image.png',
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
            Positioned(
              top: 10,
              right: 10,
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _imagePath = null;
                    _selectedPostType = PostType.text;
                  });
                },
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: Color(0x99000000),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 10,
              right: 10,
              child: GestureDetector(
                onTap: _pickImage,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: Color(0x99000000),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6.0),
        Row(
          children: [
            Text(
              _imagePath != null ? '1 photo attached' : 'No photo selected',
              style: GoogleFonts.inter(
                fontSize: 11.0,
                color: const Color(0xFF75877C),
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: _pickImage,
              child: Text(
                'Change',
                style: GoogleFonts.manrope(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF184938),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildVideoAttachmentPreview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            Container(
              height: 220,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF184938),
                borderRadius: BorderRadius.circular(16.0),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16.0),
                child: Image.asset(
                  'assets/Post/Post image.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Center(
                    child: Icon(
                      Icons.play_circle_fill_rounded,
                      size: 56,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            Center(
              child: Container(
                width: 48,
                height: 48,
                margin: const EdgeInsets.only(top: 86.0),
                decoration: const BoxDecoration(
                  color: Color(0x99000000),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  size: 28,
                  color: Colors.white,
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedPostType = PostType.text;
                  });
                },
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: Color(0x99000000),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                decoration: BoxDecoration(
                  color: const Color(0x99000000),
                  borderRadius: BorderRadius.circular(12.0),
                ),
                child: Text(
                  '0:24',
                  style: GoogleFonts.inter(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6.0),
        Row(
          children: [
            Text(
              'weekend-ride.mp4 · 0:24 · 18 MB',
              style: GoogleFonts.inter(
                fontSize: 11.0,
                color: const Color(0xFF75877C),
              ),
            ),
            const Spacer(),
            Text(
              'Replace',
              style: GoogleFonts.manrope(
                fontSize: 11.0,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF184938),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPollOptionsInput() {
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
            children: [
              Text(
                'POLL OPTIONS',
                style: GoogleFonts.manrope(
                  fontSize: 10.0,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: const Color(0xFF75877C),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedPostType = PostType.text;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(4.0),
                  decoration: const BoxDecoration(
                    color: Color(0xFFE4ECE5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: Color(0xFF152C22),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10.0),
          ...List.generate(_pollOptionControllers.length, (index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pollOptionControllers[index],
                      style: GoogleFonts.inter(
                        fontSize: 13.0,
                        color: const Color(0xFF152C22),
                      ),
                      decoration: InputDecoration(
                        hintText: 'Option ${index + 1}',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.0),
                          borderSide: const BorderSide(color: Color(0xFFE5EBE6)),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12.0,
                          vertical: 8.0,
                        ),
                      ),
                    ),
                  ),
                  if (_pollOptionControllers.length > 2) ...[
                    const SizedBox(width: 8.0),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _pollOptionControllers[index].dispose();
                          _pollOptionControllers.removeAt(index);
                        });
                      },
                      child: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Color(0xFF8A998E),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  _pollOptionControllers.add(
                    TextEditingController(
                      text: 'Option ${_pollOptionControllers.length + 1}',
                    ),
                  );
                });
              },
              icon: const Icon(Icons.add_rounded, size: 16, color: Color(0xFF184938)),
              label: Text(
                'Add option',
                style: GoogleFonts.manrope(
                  fontSize: 12.0,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF184938),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Color(0xFFE5EBE6), width: 1.0),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildToolbarButton(
            type: PostType.link,
            icon: Icons.link_rounded,
            label: 'Link',
          ),
          _buildToolbarButton(
            type: PostType.photo,
            icon: Icons.image_outlined,
            label: 'Photo',
          ),
          _buildToolbarButton(
            type: PostType.video,
            icon: Icons.videocam_outlined,
            label: 'Video',
          ),
          _buildToolbarButton(
            type: PostType.poll,
            icon: Icons.poll_outlined,
            label: 'Poll',
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarButton({
    required PostType type,
    required IconData icon,
    required String label,
  }) {
    final bool isSelected = _selectedPostType == type;

    return GestureDetector(
      onTap: () {
        if (type == PostType.photo) {
          _pickImage();
        } else if (type == PostType.video) {
          _pickVideo();
        } else {
          setState(() {
            _selectedPostType = type;
          });
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEEF5EF) : Colors.transparent,
          borderRadius: BorderRadius.circular(16.0),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected
                  ? const Color(0xFF184938)
                  : const Color(0xFF8A998E),
            ),
            const SizedBox(height: 2.0),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 10.0,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? const Color(0xFF184938)
                    : const Color(0xFF8A998E),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommunitySelectorView() {
    final communities = _filteredCommunities;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Color(0xFF152C22)),
          onPressed: () {
            setState(() {
              _showCommunitySelector = false;
            });
          },
        ),
        title: Text(
          'Select community',
          style: GoogleFonts.manrope(
            fontSize: 18.0,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF152C22),
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Where would you like to post?',
                  style: GoogleFonts.manrope(
                    fontSize: 20.0,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF152C22),
                  ),
                ),
                const SizedBox(height: 4.0),
                Text(
                  'Only communities you\'ve joined appear here.',
                  style: GoogleFonts.inter(
                    fontSize: 13.0,
                    color: const Color(0xFF75877C),
                  ),
                ),
                const SizedBox(height: 16.0),

                // Search Box
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12.0,
                    vertical: 8.0,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAFCFA),
                    borderRadius: BorderRadius.circular(14.0),
                    border: Border.all(color: const Color(0xFFE5EBE6)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF8A998E),
                        size: 20,
                      ),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: TextField(
                          controller: _searchCommunityController,
                          onChanged: (_) => setState(() {}),
                          style: GoogleFonts.inter(
                            fontSize: 13.0,
                            color: const Color(0xFF152C22),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search your communities',
                            hintStyle: GoogleFonts.inter(
                              fontSize: 13.0,
                              color: const Color(0xFF8A998E),
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12.0),

          // Public Feed Option
          ListTile(
            onTap: () {
              setState(() {
                _isPublicPost = true;
                _selectedCommunity = null;
                _showCommunitySelector = false;
              });
            },
            leading: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: Color(0xFFEEF5EF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.public_rounded,
                color: Color(0xFF184938),
                size: 22,
              ),
            ),
            title: Text(
              'Public Feed',
              style: GoogleFonts.manrope(
                fontSize: 14.0,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF152C22),
              ),
            ),
            subtitle: Text(
              'Post publicly to all RideWise members',
              style: GoogleFonts.inter(
                fontSize: 11.0,
                color: const Color(0xFF75877C),
              ),
            ),
            trailing: _isPublicPost
                ? const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF184938),
                    size: 20,
                  )
                : null,
          ),

          const Divider(color: Color(0xFFE5EBE6), height: 1.0),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
            child: Row(
              children: [
                Text(
                  'YOUR COMMUNITIES',
                  style: GoogleFonts.manrope(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: const Color(0xFF75877C),
                  ),
                ),
                const Spacer(),
                Text(
                  '${communities.length} joined',
                  style: GoogleFonts.inter(
                    fontSize: 11.0,
                    color: const Color(0xFF75877C),
                  ),
                ),
              ],
            ),
          ),

          // Joined Communities List
          Expanded(
            child: ListView.separated(
              itemCount: communities.length,
              separatorBuilder: (_, __) =>
                  const Divider(color: Color(0xFFE5EBE6), height: 1.0),
              itemBuilder: (context, index) {
                final c = communities[index];
                final bool isSelected =
                    !_isPublicPost && _selectedCommunity?.name == c.name;

                return ListTile(
                  onTap: () {
                    setState(() {
                      _isPublicPost = false;
                      _selectedCommunity = c;
                      _showCommunitySelector = false;
                    });
                  },
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.avatarBgColor,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        c.avatarText,
                        style: GoogleFonts.manrope(
                          fontSize: 14.0,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  title: Text(
                    c.name,
                    style: GoogleFonts.manrope(
                      fontSize: 14.0,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF152C22),
                    ),
                  ),
                  subtitle: Text(
                    '${c.stats} · ${c.description}',
                    style: GoogleFonts.inter(
                      fontSize: 11.0,
                      color: const Color(0xFF75877C),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: isSelected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: Color(0xFF184938),
                          size: 20,
                        )
                      : const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF8A998E),
                          size: 20,
                        ),
                );
              },
            ),
          ),

          // Bottom Info Callout
          Container(
            padding: const EdgeInsets.all(16.0),
            color: const Color(0xFFFAFCFA),
            child: Row(
              children: [
                const Icon(
                  Icons.bookmark_outline_rounded,
                  color: Color(0xFF184938),
                  size: 20,
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: Text(
                    'Want to post somewhere new? Join the community first, then come back here.',
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      color: const Color(0xFF5E7065),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
