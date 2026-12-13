import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class CreatedCommunityData {
  final String id;
  final String? creatorId;
  final String name;
  final String description;
  final String type;
  final bool isMature;
  final List<String> topics;

  const CreatedCommunityData({
    this.id = '',
    this.creatorId,
    required this.name,
    required this.description,
    required this.type,
    required this.isMature,
    required this.topics,
  });
}

class StartCommunityWizard extends StatefulWidget {
  final VoidCallback onCancel;
  final ValueChanged<CreatedCommunityData> onCreated;
  final bool isDesktop;

  const StartCommunityWizard({
    super.key,
    required this.onCancel,
    required this.onCreated,
    this.isDesktop = false,
  });

  @override
  State<StartCommunityWizard> createState() => _StartCommunityWizardState();
}

class _StartCommunityWizardState extends State<StartCommunityWizard> {
  int _currentStep = 1;

  // Step 1 State
  final TextEditingController _topicInputController = TextEditingController();
  final List<String> _topics = [];

  // Step 2 State
  String _selectedType = 'Public';
  bool _isMature = false;

  // Step 3 State
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  @override
  void dispose() {
    _topicInputController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  bool get _canProceedStep1 => _topics.isNotEmpty;
  bool get _canProceedStep2 => true;
  bool get _canCreateStep3 => _nameController.text.trim().isNotEmpty;

  bool get _isCurrentStepValid {
    switch (_currentStep) {
      case 1:
        return _canProceedStep1;
      case 2:
        return _canProceedStep2;
      case 3:
        return _canCreateStep3;
      default:
        return false;
    }
  }

  void _addTopic() {
    final rawText = _topicInputController.text.trim();
    if (rawText.isEmpty) return;

    // Remove leading # if user typed it
    final cleanTopic =
        rawText.startsWith('#') ? rawText.substring(1).trim() : rawText;

    if (cleanTopic.isEmpty) return;
    if (_topics.length >= 5) return;

    if (!_topics.contains(cleanTopic)) {
      setState(() {
        _topics.add(cleanTopic);
        _topicInputController.clear();
      });
    } else {
      _topicInputController.clear();
    }
  }

  void _removeTopic(String topic) {
    setState(() {
      _topics.remove(topic);
    });
  }

  void _handleNext() {
    if (!_isCurrentStepValid) return;

    if (_currentStep == 1) {
      setState(() => _currentStep = 2);
    } else if (_currentStep == 2) {
      setState(() => _currentStep = 3);
    } else if (_currentStep == 3) {
      _submitCommunity();
    }
  }

  void _handleBack() {
    if (_currentStep > 1) {
      setState(() => _currentStep--);
    } else {
      widget.onCancel();
    }
  }

  void _submitCommunity() {
    final rawName = _nameController.text.trim();
    final cleanName =
        rawName.startsWith('c/') ? rawName.substring(2).trim() : rawName;

    final data = CreatedCommunityData(
      id: '',
      name: cleanName,
      description: _descriptionController.text.trim(),
      type: _selectedType,
      isMature: _isMature,
      topics: List.from(_topics),
    );

    widget.onCreated(data);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Top Header
        _buildWizardHeader(),

        // Progress Bar (3 segments)
        _buildProgressBar(),

        // Step Content Area
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: widget.isDesktop ? 32.0 : 20.0,
              vertical: 24.0,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: widget.isDesktop ? 580 : double.infinity,
                ),
                child: _buildCurrentStepContent(),
              ),
            ),
          ),
        ),

        // Bottom Fixed Footer Action Bar (for Mobile & Desktop view)
        _buildBottomActionBar(),
      ],
    );
  }

  Widget _buildWizardHeader() {
    final String stepTitle = 'Start a Community';
    final String stepSubLabel = 'STEP $_currentStep OF 3';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      color: const Color(0xFFF7F9F6),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(color: const Color(0xFFE4ECE5)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A000000),
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: _handleBack,
              icon: Icon(
                _currentStep == 1
                    ? Icons.close_rounded
                    : Icons.chevron_left_rounded,
                color: const Color(0xFF152C22),
                size: 20,
              ),
              tooltip: _currentStep == 1 ? 'Close' : 'Back',
              constraints: const BoxConstraints(
                minWidth: 38,
                minHeight: 38,
              ),
              padding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(width: 12.0),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                stepTitle,
                style: GoogleFonts.manrope(
                  fontSize: 15.0,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF152C22),
                ),
              ),
              const SizedBox(height: 1.0),
              Text(
                stepSubLabel,
                style: GoogleFonts.manrope(
                  fontSize: 10.0,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: const Color(0xFF8A998E),
                ),
              ),
            ],
          ),
          const Spacer(),
          if (widget.isDesktop)
            ElevatedButton(
              onPressed: _isCurrentStepValid ? _handleNext : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF184938),
                disabledBackgroundColor: const Color(0xFFE4ECE5),
                foregroundColor: Colors.white,
                disabledForegroundColor: const Color(0xFF8A998E),
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 10.0,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.0),
                ),
              ),
              child: Text(
                _currentStep == 3 ? 'Create' : 'Next >',
                style: GoogleFonts.manrope(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    return Container(
      color: const Color(0xFFF7F9F6),
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
      child: Row(
        children: [
          Expanded(child: _buildProgressSegment(1)),
          const SizedBox(width: 6.0),
          Expanded(child: _buildProgressSegment(2)),
          const SizedBox(width: 6.0),
          Expanded(child: _buildProgressSegment(3)),
        ],
      ),
    );
  }

  Widget _buildProgressSegment(int stepNumber) {
    final bool isActive = _currentStep >= stepNumber;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      height: 3.5,
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFF184938) : const Color(0xFFE4ECE5),
        borderRadius: BorderRadius.circular(2.0),
      ),
    );
  }

  Widget _buildCurrentStepContent() {
    switch (_currentStep) {
      case 1:
        return _buildStep1();
      case 2:
        return _buildStep2();
      case 3:
        return _buildStep3();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildStep1() {
    final bool hasInputText = _topicInputController.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Discovery',
          style: GoogleFonts.manrope(
            fontSize: 11.0,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: const Color(0xFF8A998E),
          ),
        ),
        const SizedBox(height: 6.0),
        Text(
          'What is your community about?',
          style: GoogleFonts.manrope(
            fontSize: 22.0,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF152C22),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6.0),
        Text(
          'Create topics that help the right people discover your community.',
          style: GoogleFonts.inter(
            fontSize: 13.0,
            color: const Color(0xFF5E7065),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 28.0),

        // Add a topic Input Section
        Text(
          'Add a topic',
          style: GoogleFonts.inter(
            fontSize: 12.0,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF152C22),
          ),
        ),
        const SizedBox(height: 8.0),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 4.0),
          decoration: BoxDecoration(
            color: const Color(0xFFFAFCFA),
            borderRadius: BorderRadius.circular(14.0),
            border: Border.all(color: const Color(0xFFE5EBE6)),
          ),
          child: Row(
            children: [
              Text(
                '#',
                style: GoogleFonts.inter(
                  fontSize: 15.0,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF8A998E),
                ),
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: TextField(
                  controller: _topicInputController,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _addTopic(),
                  style: GoogleFonts.inter(
                    fontSize: 14.0,
                    color: const Color(0xFF152C22),
                  ),
                  decoration: InputDecoration(
                    hintText: 'e.g. Urban gardening',
                    hintStyle: GoogleFonts.inter(
                      fontSize: 14.0,
                      color: const Color(0xFF9EAFA2),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12.0),
                  ),
                ),
              ),
              const SizedBox(width: 8.0),
              GestureDetector(
                onTap: hasInputText ? _addTopic : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14.0,
                    vertical: 8.0,
                  ),
                  decoration: BoxDecoration(
                    color: hasInputText
                        ? const Color(0xFF184938)
                        : const Color(0xFFE5EBE6),
                    borderRadius: BorderRadius.circular(10.0),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add_rounded,
                        size: 14,
                        color: hasInputText
                            ? Colors.white
                            : const Color(0xFF8A998E),
                      ),
                      const SizedBox(width: 4.0),
                      Text(
                        'Add',
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w700,
                          color: hasInputText
                              ? Colors.white
                              : const Color(0xFF8A998E),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6.0),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Tap Add to save',
              style: GoogleFonts.inter(
                fontSize: 11.0,
                color: const Color(0xFF75877C),
              ),
            ),
            Text(
              '${_topics.length}/5 topics',
              style: GoogleFonts.inter(
                fontSize: 11.0,
                color: const Color(0xFF75877C),
              ),
            ),
          ],
        ),

        if (_topics.isNotEmpty) ...[
          const SizedBox(height: 16.0),
          Wrap(
            spacing: 8.0,
            runSpacing: 8.0,
            children: _topics.map((topic) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12.0,
                  vertical: 7.0,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF5EF),
                  borderRadius: BorderRadius.circular(20.0),
                  border: Border.all(color: const Color(0xFFD4E5D7)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '# $topic',
                      style: GoogleFonts.inter(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF184938),
                      ),
                    ),
                    const SizedBox(width: 6.0),
                    GestureDetector(
                      onTap: () => _removeTopic(topic),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 14.0,
                        color: Color(0xFF184938),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],

        const SizedBox(height: 36.0),

        // Info Card
        Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: const Color(0xFFFAFCFA),
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(color: const Color(0xFFE5EBE6)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: Color(0xFFEEF5EF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lightbulb_outline_rounded,
                  size: 18,
                  color: Color(0xFF184938),
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Make your community easy to find',
                      style: GoogleFonts.manrope(
                        fontSize: 13.0,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF152C22),
                      ),
                    ),
                    const SizedBox(height: 3.0),
                    Text(
                      'Add at least one specific topic. You can create up to five.',
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        color: const Color(0xFF75877C),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Access',
          style: GoogleFonts.manrope(
            fontSize: 11.0,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: const Color(0xFF8A998E),
          ),
        ),
        const SizedBox(height: 6.0),
        Text(
          'Choose a community type',
          style: GoogleFonts.manrope(
            fontSize: 22.0,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF152C22),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6.0),
        Text(
          'Decide who can discover, view, and contribute to your community.',
          style: GoogleFonts.inter(
            fontSize: 13.0,
            color: const Color(0xFF5E7065),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 24.0),

        // Type Options
        _buildTypeOptionCard(
          title: 'Public',
          subtitle: 'Anyone can find, view, and contribute',
          icon: Icons.language_rounded,
          typeKey: 'Public',
        ),
        const SizedBox(height: 12.0),
        _buildTypeOptionCard(
          title: 'Restricted',
          subtitle: 'Anyone can view, but you choose who can contribute',
          icon: Icons.visibility_outlined,
          typeKey: 'Restricted',
        ),
        const SizedBox(height: 12.0),
        _buildTypeOptionCard(
          title: 'Private',
          subtitle: 'Only approved members can view and contribute',
          icon: Icons.lock_outline_rounded,
          typeKey: 'Private',
        ),
        const SizedBox(height: 12.0),

        // Mature Community Switch Card
        Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: const Color(0xFFFAFCFA),
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(color: const Color(0xFFE5EBE6)),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF5EF),
                  borderRadius: BorderRadius.circular(10.0),
                ),
                alignment: Alignment.center,
                child: Text(
                  '18+',
                  style: GoogleFonts.manrope(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF152C22),
                  ),
                ),
              ),
              const SizedBox(width: 14.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mature community',
                      style: GoogleFonts.manrope(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF152C22),
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      'Members must be over 18 to view and contribute',
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        color: const Color(0xFF75877C),
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _isMature,
                activeColor: const Color(0xFF184938),
                onChanged: (val) => setState(() => _isMature = val),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTypeOptionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required String typeKey,
  }) {
    final bool isSelected = _selectedType == typeKey;

    return GestureDetector(
      onTap: () => setState(() => _selectedType = typeKey),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16.0),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF184938) : const Color(0xFFFAFCFA),
          borderRadius: BorderRadius.circular(16.0),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF184938)
                : const Color(0xFFE5EBE6),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF235A47)
                    : const Color(0xFFEEF5EF),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 20,
                color: isSelected
                    ? const Color(0xFF86CE90)
                    : const Color(0xFF152C22),
              ),
            ),
            const SizedBox(width: 14.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.manrope(
                      fontSize: 14.0,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : const Color(0xFF152C22),
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 11.0,
                      color: isSelected
                          ? const Color(0xFFC0D6C8)
                          : const Color(0xFF75877C),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10.0),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF86CE90)
                      : const Color(0xFFC0C9C2),
                  width: isSelected ? 6.0 : 1.5,
                ),
                color: isSelected ? Colors.white : Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep3() {
    final String nameText = _nameController.text;
    final String descText = _descriptionController.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'The essentials',
          style: GoogleFonts.manrope(
            fontSize: 11.0,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: const Color(0xFF8A998E),
          ),
        ),
        const SizedBox(height: 6.0),
        Text(
          'Tell us about your community',
          style: GoogleFonts.manrope(
            fontSize: 22.0,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF152C22),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6.0),
        Text(
          'A clear name and description help people know they belong here.',
          style: GoogleFonts.inter(
            fontSize: 13.0,
            color: const Color(0xFF5E7065),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 24.0),

        // Community Name Field
        Text(
          'Community name',
          style: GoogleFonts.inter(
            fontSize: 12.0,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF152C22),
          ),
        ),
        const SizedBox(height: 8.0),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 4.0),
          decoration: BoxDecoration(
            color: const Color(0xFFFAFCFA),
            borderRadius: BorderRadius.circular(14.0),
            border: Border.all(color: const Color(0xFFE5EBE6)),
          ),
          child: Row(
            children: [
              Text(
                'c/',
                style: GoogleFonts.inter(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF152C22),
                ),
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: TextField(
                  controller: _nameController,
                  maxLength: 21,
                  onChanged: (_) => setState(() {}),
                  style: GoogleFonts.inter(
                    fontSize: 14.0,
                    color: const Color(0xFF152C22),
                  ),
                  decoration: InputDecoration(
                    hintText: 'yourcommunity',
                    hintStyle: GoogleFonts.inter(
                      fontSize: 14.0,
                      color: const Color(0xFF9EAFA2),
                    ),
                    counterText: '',
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12.0),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4.0),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            '${nameText.length}/21',
            style: GoogleFonts.inter(
              fontSize: 11.0,
              color: const Color(0xFF75877C),
            ),
          ),
        ),
        const SizedBox(height: 18.0),

        // Description Field
        Text(
          'Description',
          style: GoogleFonts.inter(
            fontSize: 12.0,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF152C22),
          ),
        ),
        const SizedBox(height: 8.0),
        Container(
          padding: const EdgeInsets.all(14.0),
          decoration: BoxDecoration(
            color: const Color(0xFFFAFCFA),
            borderRadius: BorderRadius.circular(14.0),
            border: Border.all(color: const Color(0xFFE5EBE6)),
          ),
          child: TextField(
            controller: _descriptionController,
            maxLength: 500,
            minLines: 4,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
            style: GoogleFonts.inter(
              fontSize: 13.0,
              color: const Color(0xFF152C22),
              height: 1.4,
            ),
            decoration: InputDecoration(
              hintText: 'What brings this community together?',
              hintStyle: GoogleFonts.inter(
                fontSize: 13.0,
                color: const Color(0xFF9EAFA2),
              ),
              counterText: '',
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
        const SizedBox(height: 4.0),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            '${descText.length}/500',
            style: GoogleFonts.inter(
              fontSize: 11.0,
              color: const Color(0xFF75877C),
            ),
          ),
        ),
        const SizedBox(height: 24.0),

        // Ready to Create Summary Box
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F9F6),
            borderRadius: BorderRadius.circular(14.0),
            border: Border.all(color: const Color(0xFFE5EBE6)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ready to create',
                      style: GoogleFonts.inter(
                        fontSize: 10.0,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: const Color(0xFF8A998E),
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      '$_selectedType${_isMature ? ' · 18+' : ''}',
                      style: GoogleFonts.manrope(
                        fontSize: 13.0,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF152C22),
                      ),
                    ),
                  ],
                ),
              ),
              if (_topics.isNotEmpty)
                Wrap(
                  spacing: 4.0,
                  children: _topics.map((t) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8.0,
                        vertical: 3.0,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF5EF),
                        borderRadius: BorderRadius.circular(6.0),
                      ),
                      child: Text(
                        '#$t',
                        style: GoogleFonts.inter(
                          fontSize: 11.0,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF184938),
                        ),
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomActionBar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20.0),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color: Color(0xFFE5EBE6),
            width: 1.0,
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: widget.isDesktop ? 580 : double.infinity,
          ),
          child: ElevatedButton(
            onPressed: _isCurrentStepValid ? _handleNext : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF184938),
              disabledBackgroundColor: const Color(0xFFE4ECE5),
              foregroundColor: Colors.white,
              disabledForegroundColor: const Color(0xFF8A998E),
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.0),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _currentStep == 3 ? 'Create' : 'Next >',
                  style: GoogleFonts.manrope(
                    fontSize: 15.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
