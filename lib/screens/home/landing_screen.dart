import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/account_permissions.dart';
import '../../models/local_account.dart';
import '../../models/onboarding_option.dart';
import '../../widgets/home/landing_option_card.dart';
import '../../widgets/home/landing_sidebar.dart';
import '../../widgets/home/start_community_wizard.dart';
import '../../widgets/home/discover_communities_view.dart';
import '../../widgets/home/community_detail_view.dart';
import '../../widgets/home/home_feed_view.dart';
import 'chat_screen.dart';
import '../profile_screen.dart';
import '../../services/chat_service.dart';
import '../../services/account_repository.dart';
import '../../services/local_account_service.dart';
import '../../services/supabase/supabase_account_repository.dart';
import '../../config/supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LandingScreen extends StatefulWidget {
  final LocalAccount? account;
  final VoidCallback? onLogout;
  final AccountRepository? accountRepository;

  const LandingScreen({
    super.key,
    this.account,
    this.onLogout,
    this.accountRepository,
  });

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  static const Color _landingBgColor = Color(0xFFF7F9F6);

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int? _selectedIndex;
  int _activeNavIndex = 0;
  CommunityModel? _selectedCommunity;
  final List<CreatedCommunityData> _userCommunities = [];
  LocalAccount? _localAccount;

  @override
  void initState() {
    super.initState();
    _localAccount = widget.account;
    final chatService = ChatService();
    final repo = SupabaseConfig.isConfigured
        ? SupabaseAccountRepository(client: Supabase.instance.client)
        : widget.accountRepository ?? LocalAccountService();
    chatService.setAccountRepository(repo);
    chatService.setCurrentUser(widget.account);
    _loadJoinedCommunities();
  }

  Future<void> _loadJoinedCommunities() async {
    final AccountRepository repo = widget.accountRepository ??
        (SupabaseConfig.isConfigured
            ? SupabaseAccountRepository(client: Supabase.instance.client)
            : LocalAccountService());

    try {
      final joined = await repo.fetchJoinedCommunities();
      if (!mounted) return;
      setState(() {
        _userCommunities.clear();
        for (final c in joined) {
          _userCommunities.add(CreatedCommunityData(
            id: c['id'] as String,
            creatorId: c['creator_id'] as String?,
            name: (c['name'] as String).replaceFirst('c/', ''),
            description: c['description'] as String? ?? '',
            type: c['type'] as String,
            isMature: c['is_mature'] == true,
            topics: List<String>.from(c['topics'] as List? ?? []),
          ));
        }
      });
    } catch (_) {}
  }

  static const List<OnboardingOption> _aspirantOptions = [
    OnboardingOption(
      id: 'aspirant_guides',
      stepNumber: '01',
      category: 'LEARN',
      title: 'Explore cycling basics',
      description:
          'Discover beginner-friendly guides on bike types, comfort, sizing, and riding confidence.',
      actionLabel: 'Start learning',
      icon: Icons.explore_outlined,
      requiredPermission: AppFeaturePermission.exploreLearningGuides,
    ),
    OnboardingOption(
      id: 'aspirant_community',
      stepNumber: '02',
      category: 'CONNECT',
      title: 'Explore riding communities',
      description:
          'Browse welcoming cycling groups near you and see how riders share routes and tips.',
      actionLabel: 'Browse communities',
      icon: Icons.groups_rounded,
      requiredPermission: AppFeaturePermission.browseCommunities,
    ),
    OnboardingOption(
      id: 'aspirant_overview',
      stepNumber: '03',
      category: 'GETTING STARTED',
      title: 'Learn about RideWise roles',
      description:
          'See how Cyclists and Bicycle Fitters use RideWise whenever you feel ready to take the next step.',
      actionLabel: 'Read overview',
      icon: Icons.menu_book_rounded,
      requiredPermission: AppFeaturePermission.exploreLearningGuides,
    ),
  ];

  static const List<OnboardingOption> _cyclistOptions = [
    OnboardingOption(
      id: 'build_bike',
      stepNumber: '01',
      category: 'PERSONALIZE',
      title: 'Create or build a bike',
      description:
          'Start with your body, riding style and preferences to shape a bike that feels made for you.',
      actionLabel: 'Start building',
      icon: Icons.directions_bike_rounded,
      requiredPermission: AppFeaturePermission.buildBikeProfile,
    ),
    OnboardingOption(
      id: 'discover_community',
      stepNumber: '02',
      category: 'CONNECT',
      title: 'Discover communities',
      description:
          'Find riders who share your pace, your routes and the way you like to ride—or create your own.',
      actionLabel: 'Explore communities',
      icon: Icons.groups_rounded,
      requiredPermission: AppFeaturePermission.browseCommunities,
    ),
    OnboardingOption(
      id: 'find_fitter',
      stepNumber: '03',
      category: 'GET EXPERT HELP',
      title: 'Find a professional fitter',
      description:
          'Connect with verified bicycle fitters who can help you ride with more comfort and confidence.',
      actionLabel: 'Browse fitters',
      icon: Icons.tune_rounded,
      requiredPermission: AppFeaturePermission.bookBikeFit,
    ),
  ];

  static const List<OnboardingOption> _fitterOptions = [
    OnboardingOption(
      id: 'fitter_practice',
      stepNumber: '01',
      category: 'PRACTICE',
      title: 'Manage fitting practice',
      description:
          'Review your fitting studio profile, specialization, and availability for local cyclists.',
      actionLabel: 'Open practice',
      icon: Icons.tune_rounded,
      requiredPermission: AppFeaturePermission.manageFittingPractice,
    ),
    OnboardingOption(
      id: 'discover_community',
      stepNumber: '02',
      category: 'CONNECT',
      title: 'Connect with cyclists',
      description:
          'Engage with riding communities and help riders improve bike comfort and ergonomics.',
      actionLabel: 'Explore communities',
      icon: Icons.groups_rounded,
      requiredPermission: AppFeaturePermission.connectWithFitClients,
    ),
    OnboardingOption(
      id: 'fitter_credentials',
      stepNumber: '03',
      category: 'CREDENTIALS',
      title: 'Professional credentials',
      description:
          'Check your submitted bicycle fitting certifications and verification status.',
      actionLabel: 'View credentials',
      icon: Icons.verified_outlined,
      requiredPermission: AppFeaturePermission.submitFitterCredentials,
    ),
  ];

  static final List<OnboardingOption> _multiRoleOptions = [
    ..._cyclistOptions,
    OnboardingOption(
      id: _fitterOptions[0].id,
      stepNumber: '04',
      category: _fitterOptions[0].category,
      title: _fitterOptions[0].title,
      description: _fitterOptions[0].description,
      actionLabel: _fitterOptions[0].actionLabel,
      icon: _fitterOptions[0].icon,
      requiredPermission: _fitterOptions[0].requiredPermission,
    ),
    OnboardingOption(
      id: _fitterOptions[1].id,
      stepNumber: '05',
      category: _fitterOptions[1].category,
      title: _fitterOptions[1].title,
      description: _fitterOptions[1].description,
      actionLabel: _fitterOptions[1].actionLabel,
      icon: _fitterOptions[1].icon,
      requiredPermission: _fitterOptions[1].requiredPermission,
    ),
    OnboardingOption(
      id: _fitterOptions[2].id,
      stepNumber: '06',
      category: _fitterOptions[2].category,
      title: _fitterOptions[2].title,
      description: _fitterOptions[2].description,
      actionLabel: _fitterOptions[2].actionLabel,
      icon: _fitterOptions[2].icon,
      requiredPermission: _fitterOptions[2].requiredPermission,
    ),
  ];

  bool get _isMultiRole => (_localAccount ?? widget.account)?.isMultiRole ?? false;
  bool get _isAspirantOnly => (_localAccount ?? widget.account)?.isAspirantOnly ?? false;
  bool get _isFitterOnly => (_localAccount ?? widget.account)?.isFitterOnly ?? false;

  List<OnboardingOption> get _options {
    if (_isMultiRole) return _multiRoleOptions;
    if (_isAspirantOnly) return _aspirantOptions;
    if (_isFitterOnly) return _fitterOptions;
    return _cyclistOptions;
  }

  void _handleOptionSelect(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _closeDrawerIfOpen() {
    if (_scaffoldKey.currentState?.isDrawerOpen == true) {
      _scaffoldKey.currentState?.closeDrawer();
    }
  }

  void _handleNavSelect(int index) {
    _closeDrawerIfOpen();
    if (index == 2) {
      final account = widget.account;
      if (account != null &&
          !account.hasPermission(AppFeaturePermission.createCommunity)) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'This feature is not available for your account role.',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            backgroundColor: const Color(0xFFC24136),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
        return;
      }
    }
    setState(() {
      _activeNavIndex = index;
      _selectedCommunity = null;
    });
  }

  void _handleCommunitySelected(CommunityModel community) {
    setState(() {
      _selectedCommunity = community;
    });
  }

  void _handleUserCommunitySelected(CreatedCommunityData createdData) {
    _closeDrawerIfOpen();
    final account = _localAccount ?? widget.account;
    final rawTopics = createdData.topics.isNotEmpty ? createdData.topics : ['General'];
    final model = CommunityModel(
      id: createdData.id,
      creatorId: createdData.creatorId ?? account?.id,
      name: 'c/${createdData.name}',
      description: createdData.description.isNotEmpty
          ? createdData.description
          : 'Community created by you.',
      category: rawTopics.firstOrNull ?? 'General',
      topics: rawTopics,
      stats: '${createdData.type}${createdData.isMature ? ' · 18+' : ''}',
      avatarText: createdData.name.isNotEmpty
          ? createdData.name.substring(0, 1).toUpperCase()
          : 'C',
      avatarBgColor: const Color(0xFF184938),
      icon: Icons.groups_rounded,
      type: createdData.type,
      isMature: createdData.isMature,
      isJoined: true,
    );

    setState(() {
      _selectedCommunity = model;
    });
  }

  void _handleCommunityCreated(CreatedCommunityData data) async {
    final account = _localAccount ?? widget.account;
    if (account == null) return;

    final AccountRepository repo = widget.accountRepository ??
        (SupabaseConfig.isConfigured
            ? SupabaseAccountRepository(client: Supabase.instance.client)
            : LocalAccountService());

    try {
      // 1. Save to database
      final communityId = await repo.createCommunity(
        name: data.name,
        description: data.description,
        type: data.type,
        isMature: data.isMature,
        topics: data.topics,
      );

      final createdDataWithId = CreatedCommunityData(
        id: communityId,
        creatorId: account.id,
        name: data.name,
        description: data.description,
        type: data.type,
        isMature: data.isMature,
        topics: data.topics,
      );

      // 2. Update local state
      setState(() {
        _userCommunities.add(createdDataWithId);
        _activeNavIndex = 0;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Color(0xFF86CE90)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Community "c/${data.name}" created successfully!',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF184938),
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to create community: ${e.toString()}',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            backgroundColor: const Color(0xFFC24136),
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  void _handleContinue() {
    if (_selectedIndex == null) return;
    final selectedOption = _options[_selectedIndex!];
    final account = widget.account;
    final requiredPermission = selectedOption.requiredPermission;
    if (account != null &&
        requiredPermission != null &&
        !account.hasPermission(requiredPermission)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'This feature is not available for your account role.',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: const Color(0xFFC24136),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }

    if (selectedOption.id == 'discover_community' ||
        selectedOption.id == 'aspirant_community') {
      setState(() {
        _activeNavIndex = 1;
      });
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF86CE90)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Proceeding to: ${selectedOption.title}',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF184938),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _handleSkip() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Skipped onboarding preferences',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        backgroundColor: const Color(0xFF5E7065),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _handleLogout() {
    _closeDrawerIfOpen();
    if (widget.onLogout != null) {
      widget.onLogout!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _handleProfileTap() {
    _closeDrawerIfOpen();
    final account = _localAccount ?? widget.account;
    final AccountRepository repo = widget.accountRepository ??
        (SupabaseConfig.isConfigured
            ? SupabaseAccountRepository(client: Supabase.instance.client)
            : LocalAccountService());
        
    if (account != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ProfileScreen(
            account: account,
            repository: repo,
            onAccountUpdated: (updated) {
              setState(() {
                _localAccount = updated;
              });
              ChatService().setCurrentUser(updated);
            },
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = _localAccount ?? widget.account;
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth >= 900;

        Widget mainContent;
        if (_selectedCommunity != null) {
          mainContent = CommunityDetailView(
            community: _selectedCommunity!,
            onBack: () {
              setState(() {
                _selectedCommunity = null;
              });
            },
            onCommunityJoinedChanged: _loadJoinedCommunities,
          );
        } else if (_activeNavIndex == 0) {
          // Home Feed (Public news feed - Picture 1)
          mainContent = HomeFeedView(
            userCommunities: _userCommunities,
            onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
            onDiscoverCommunitiesTap: () => _handleNavSelect(1),
            onStartCommunityTap: () => _handleNavSelect(2),
            onCommunityTap: _handleCommunitySelected,
            onCommunityJoinedChanged: _loadJoinedCommunities,
          );
          } else if (_activeNavIndex == 1) {
            // Discover Communities
            mainContent = DiscoverCommunitiesView(
              userCommunities: _userCommunities,
              onStartCommunity: () => _handleNavSelect(2),
              onCommunityTap: _handleCommunitySelected,
              onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
              onCommunityJoinedChanged: _loadJoinedCommunities,
            );
          } else if (_activeNavIndex == 2) {
            // Start a Community Wizard
            mainContent = StartCommunityWizard(
              isDesktop: isDesktop,
              onCancel: () => _handleNavSelect(0),
              onCreated: _handleCommunityCreated,
            );
        } else if (_activeNavIndex == 4) {
          // Messages / ChatScreen
          mainContent = ChatScreen(
            onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
          );
        } else if (_activeNavIndex == 3) {
          // About / Onboarding Preferences
          mainContent = SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 56.0 : 20.0,
              vertical: isDesktop ? 24.0 : 16.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeadingSection(),
                SizedBox(height: isDesktop ? 36.0 : 28.0),
                _buildOptionsGrid(isDesktop: isDesktop),
                if (!isDesktop) const SizedBox(height: 20.0),
              ],
            ),
          );
        } else {
          // Fallback to Home Feed
          mainContent = HomeFeedView(
            userCommunities: _userCommunities,
            onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
            onDiscoverCommunitiesTap: () => _handleNavSelect(1),
            onStartCommunityTap: () => _handleNavSelect(2),
            onCommunityTap: _handleCommunitySelected,
            onCommunityJoinedChanged: _loadJoinedCommunities,
          );
        }

        if (isDesktop) {
          return Scaffold(
            backgroundColor: _landingBgColor,
            body: Row(
              children: [
                // Desktop Sidebar Dashboard
                LandingSidebar(
                  activeNavIndex: _activeNavIndex,
                  onNavSelect: _handleNavSelect,
                  account: account,
                  userCommunities: _userCommunities,
                  onUserCommunityTap: _handleUserCommunitySelected,
                  onLogout: _handleLogout,
                  onProfileTap: _handleProfileTap,
                ),
                // Main Content Area
                Expanded(
                  child: Column(
                    children: [
                      // Main Content Scrollable Area
                      Expanded(child: mainContent),
                      // Bottom Footer Bar (only for About option grid)
                      if (_activeNavIndex == 3 && _selectedCommunity == null)
                        _buildBottomFooter(
                          onSkip: _handleSkip,
                          onContinue: _handleContinue,
                          selectedIndex: _selectedIndex,
                          options: _options,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        } else {
          // Mobile Portrait Layout
          return Scaffold(
            key: _scaffoldKey,
            backgroundColor: _landingBgColor,
            drawer: Drawer(
              shape: const RoundedRectangleBorder(),
              child: LandingSidebar(
                activeNavIndex: _activeNavIndex,
                onNavSelect: _handleNavSelect,
                account: account,
                userCommunities: _userCommunities,
                onUserCommunityTap: _handleUserCommunitySelected,
                onLogout: _handleLogout,
                onProfileTap: _handleProfileTap,
              ),
            ),
            body: SafeArea(
              child: _selectedCommunity != null ||
                      _activeNavIndex == 0 ||
                      _activeNavIndex == 1 ||
                      _activeNavIndex == 2 ||
                      _activeNavIndex == 4
                  ? mainContent
                  : Column(
                      children: [
                        Expanded(child: mainContent),
                        _buildBottomFooter(
                          onSkip: _handleSkip,
                          onContinue: _handleContinue,
                          selectedIndex: _selectedIndex,
                          options: _options,
                          isMobile: true,
                        ),
                      ],
                    ),
            ),
          );
        }
      },
    );
  }

  Widget _buildHeadingSection() {
    final account = widget.account;
    final String? proName = account?.professionalDisplayName;
    final bool hasProName = proName != null && proName.trim().isNotEmpty;

    final String greetingPrefix =
        account != null && account.isReturningUser ? 'Welcome back' : 'Welcome';

    final String headingTitle;
    if (account == null) {
      headingTitle = 'Where would you like to\nbegin?';
    } else if (_isFitterOnly && hasProName) {
      headingTitle = '$greetingPrefix,\n${proName.trim()}';
    } else {
      headingTitle = '$greetingPrefix,\n${account.fullName}';
    }

    final String subtitle;
    if (_isMultiRole) {
      subtitle = account?.shopOrBusinessName?.isNotEmpty == true
          ? '${account!.shopOrBusinessName} · Build your ideal bike, connect with riders, and manage your bicycle fitting practice.'
          : 'Build your ideal bike, meet your cycling community, and manage your bicycle fitting practice all in one place.';
    } else if (_isAspirantOnly) {
      subtitle =
          'Learn cycling essentials at your own pace, explore welcoming communities, and get familiar with RideWise before riding in.';
    } else if (_isFitterOnly) {
      subtitle = account?.shopOrBusinessName?.isNotEmpty == true
          ? '${account!.shopOrBusinessName} · Manage your bicycle fitting practice and connect with riders.'
          : 'Manage your bicycle fitting workspace, credentials, and cyclist connections.';
    } else {
      subtitle =
          'Build your ideal bike, meet your cycling community, or find an expert who can\nhelp make every ride feel right.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'YOUR NEXT CHAPTER',
          style: GoogleFonts.manrope(
            fontSize: 12.0,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: const Color(0xFF637368),
          ),
        ),
        const SizedBox(height: 12.0),
        Text(
          headingTitle,
          style: GoogleFonts.manrope(
            fontSize: 36.0,
            fontWeight: FontWeight.w800,
            height: 1.15,
            color: const Color(0xFF152C22),
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 16.0),
        Text(
          subtitle,
          style: GoogleFonts.inter(
            fontSize: 15.0,
            height: 1.5,
            color: const Color(0xFF5B6E63),
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }

  Widget _buildOptionsGrid({required bool isDesktop}) {
    if (isDesktop) {
      final rows = <Widget>[];
      for (var start = 0; start < _options.length; start += 3) {
        final end =
            (start + 3 <= _options.length) ? start + 3 : _options.length;
        final rowChildren = <Widget>[];
        for (var index = start; index < end; index++) {
          final option = _options[index];
          final isSelected = _selectedIndex == index;
          rowChildren.add(
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: index < end - 1 ? 20.0 : 0.0,
                ),
                child: LandingOptionCard(
                  option: option,
                  isSelected: isSelected,
                  onTap: () => _handleOptionSelect(index),
                ),
              ),
            ),
          );
        }
        // Keep 3-column alignment if row has fewer than 3 cards
        for (var pad = end - start; pad < 3; pad++) {
          rowChildren.add(const Expanded(child: SizedBox.shrink()));
        }
        rows.add(
          Padding(
            padding: EdgeInsets.only(
              bottom: end < _options.length ? 20.0 : 0.0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rowChildren,
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: rows,
      );
    } else {
      return Column(
        children: List.generate(_options.length, (index) {
          final option = _options[index];
          final isSelected = _selectedIndex == index;

          return Padding(
            padding: EdgeInsets.only(
              bottom: index < _options.length - 1 ? 16.0 : 0.0,
            ),
            child: LandingOptionCard(
              option: option,
              isSelected: isSelected,
              onTap: () => _handleOptionSelect(index),
            ),
          );
        }),
      );
    }
  }

  Widget _buildBottomFooter({
    required VoidCallback onSkip,
    required VoidCallback onContinue,
    required int? selectedIndex,
    required List<OnboardingOption> options,
    bool isMobile = false,
  }) {
    final bool hasSelection = selectedIndex != null;
    final selectedOption = hasSelection ? options[selectedIndex] : null;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 20.0 : 40.0,
        vertical: 18.0,
      ),
      decoration: const BoxDecoration(
        color: _landingBgColor,
        border: Border(
          top: BorderSide(
            color: Color(0xFFE5EBE6),
            width: 1.0,
          ),
        ),
      ),
      child: isMobile
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: onSkip,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14.0),
                        ),
                        child: Text(
                          'Skip for now',
                          style: GoogleFonts.inter(
                            color: const Color(0xFF5B6E63),
                            fontWeight: FontWeight.w600,
                            fontSize: 14.0,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12.0),
                    Expanded(
                      flex: 2,
                      child: _ActionButton(
                        hasSelection: hasSelection,
                        label: hasSelection
                            ? '${selectedOption!.actionLabel} →'
                            : 'Choose an option →',
                        onTap: onContinue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10.0),
                Text(
                  'You can come back and update your preferences anytime.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 12.0,
                    color: const Color(0xFF75877C),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Text(
                    'You can come back and update your preferences anytime.',
                    style: GoogleFonts.inter(
                      fontSize: 13.0,
                      color: const Color(0xFF75877C),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 16.0),
                TextButton(
                  onPressed: onSkip,
                  child: Text(
                    'Skip for now',
                    style: GoogleFonts.inter(
                      color: const Color(0xFF5B6E63),
                      fontWeight: FontWeight.w600,
                      fontSize: 14.0,
                    ),
                  ),
                ),
                const SizedBox(width: 16.0),
                _ActionButton(
                  hasSelection: hasSelection,
                  label: hasSelection
                      ? '${selectedOption!.actionLabel} →'
                      : 'Choose an option →',
                  onTap: onContinue,
                ),
              ],
            ),
    );
  }
}

class _ActionButton extends StatefulWidget {
  final bool hasSelection;
  final String label;
  final VoidCallback onTap;

  const _ActionButton({
    required this.hasSelection,
    required this.label,
    required this.onTap,
  });

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedScale(
        scale: (widget.hasSelection && _isHovered) ? 1.03 : 1.0,
        duration: const Duration(milliseconds: 150),
        child: ElevatedButton(
          onPressed: widget.hasSelection ? widget.onTap : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.hasSelection
                ? (_isHovered
                    ? const Color(0xFF103628)
                    : const Color(0xFF184938))
                : const Color(0xFFE2E7E3),
            foregroundColor:
                widget.hasSelection ? Colors.white : const Color(0xFF94A198),
            disabledBackgroundColor: const Color(0xFFE2E7E3),
            disabledForegroundColor: const Color(0xFF94A198),
            elevation: widget.hasSelection ? (_isHovered ? 4 : 2) : 0,
            shadowColor: const Color(0x40184938),
            padding: const EdgeInsets.symmetric(
              horizontal: 20.0,
              vertical: 16.0,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.0),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.label,
              maxLines: 1,
              style: GoogleFonts.manrope(
                fontSize: 14.0,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
