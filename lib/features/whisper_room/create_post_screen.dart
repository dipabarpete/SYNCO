import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../../models/community_post.dart';
import '../../providers/app_providers.dart';

Uint8List _compressAndStripExif(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    throw const FormatException('Could not decode the selected image.');
  }
  final oriented = img.bakeOrientation(decoded);
  const maxDimension = 1280;
  final img.Image resized;
  if (oriented.width > maxDimension || oriented.height > maxDimension) {
    resized = oriented.width >= oriented.height
        ? img.copyResize(oriented, width: maxDimension)
        : img.copyResize(oriented, height: maxDimension);
  } else {
    resized = oriented;
  }
  // Fresh JPEG encoding strips all EXIF, GPS location, and camera metadata.
  return Uint8List.fromList(img.encodeJpg(resized, quality: 78));
}

class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({super.key});

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _pollQuestionController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  bool _isAnonymous = false;
  String _selectedCategory = 'PCOS/PCOD Support';
  bool _isProcessingImage = false;
  bool _isSubmitting = false;
  Uint8List? _compressedImageBytes;

  final List<String> _categories = [
    'PCOS/PCOD Support',
    'Periods & Flow Talk',
    'Mental Wellness & Mood',
    'Exercise & Nutrition',
    'Reproductive Health',
    'General',
  ];

  static const List<Color> _pastelChipColors = [
    Color(0xFFFDF0F4),
    Color(0xFFFFF4E8),
    Color(0xFFF3F7EC),
    Color(0xFFF5EFFA),
    Color(0xFFFFEFF2),
    Color(0xFFF3EFE8),
  ];

  // Poll state
  bool _showPollSection = false;
  final List<TextEditingController> _pollOptionControllers = [
    TextEditingController(text: 'Option 1'),
    TextEditingController(text: 'Option 2'),
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _pollQuestionController.dispose();
    for (final controller in _pollOptionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _showImageSourceSheet() async {
    if (_isSubmitting || _isProcessingImage) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.creamWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderGrey,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Add a photo',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Location and camera EXIF data are removed automatically.',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: AppColors.textMedium,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                tileColor: AppColors.pureWhite,
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.accentPink,
                ),
                title: Text(
                  'Choose from Gallery',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                tileColor: AppColors.pureWhite,
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: AppColors.darkGreen,
                ),
                title: Text(
                  'Take a Photo',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );

    if (source != null) {
      await _pickAndPrepareImage(source);
    }
  }

  Future<void> _pickAndPrepareImage(ImageSource source) async {
    setState(() => _isProcessingImage = true);
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (picked == null) {
        if (mounted) setState(() => _isProcessingImage = false);
        return;
      }

      final rawBytes = await picked.readAsBytes();
      final strippedBytes = await compute(_compressAndStripExif, rawBytes);

      if (strippedBytes.lengthInBytes > 5 * 1024 * 1024) {
        if (!mounted) return;
        setState(() => _isProcessingImage = false);
        _showError('Please choose a smaller image (under 5 MB).');
        return;
      }

      if (!mounted) return;
      setState(() {
        _compressedImageBytes = strippedBytes;
        _isProcessingImage = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessingImage = false);
      _showError('Could not prepare that image. Please try another photo.');
    }
  }

  void _removeSelectedImage() {
    if (_isSubmitting) return;
    setState(() {
      _compressedImageBytes = null;
    });
  }

  void _addPollOption() {
    if (_pollOptionControllers.length < 6) {
      setState(() {
        _pollOptionControllers.add(
          TextEditingController(
            text: 'Option ${_pollOptionControllers.length + 1}',
          ),
        );
      });
    } else {
      _showError('Maximum 6 options allowed per poll.');
    }
  }

  void _removePollOption(int index) {
    if (_pollOptionControllers.length > 2) {
      setState(() {
        final removed = _pollOptionControllers.removeAt(index);
        removed.dispose();
      });
    } else {
      _showError('Minimum 2 poll options required.');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.accentCoral,
        ),
      );
  }

  Future<void> _publishPost() async {
    if (_isSubmitting || _isProcessingImage) return;

    if (_titleController.text.trim().isEmpty) {
      _showError('Please enter a post title.');
      return;
    }
    if (_contentController.text.trim().isEmpty) {
      _showError('Please share what is on your mind.');
      return;
    }

    List<PollOption>? pollOptions;
    if (_showPollSection) {
      final validOptions = _pollOptionControllers
          .map((c) => c.text.trim())
          .where((t) => t.isNotEmpty)
          .toList();
      if (validOptions.length < 2) {
        _showError('Please enter at least 2 poll options.');
        return;
      }
      pollOptions = validOptions.asMap().entries.map((entry) {
        return PollOption(
          id: 'opt_${entry.key}',
          text: entry.value,
          votes: 0,
        );
      }).toList();
    }

    setState(() => _isSubmitting = true);

    try {
      final userProfile = ref.read(effectiveUserProfileProvider);
      final newPost = CommunityPost(
        id: '',
        authorId: userProfile.id,
        authorName: _isAnonymous ? 'Anonymous' : userProfile.username,
        authorAvatar: _isAnonymous ? '' : userProfile.avatarUrl,
        isAnonymous: _isAnonymous,
        isMine: true,
        category: _selectedCategory,
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        createdAt: DateTime.now(),
        likesCount: 0,
        commentsCount: 0,
        pollOptions: pollOptions,
      );

      final published = await ref
          .read(whisperRoomProvider.notifier)
          .addPost(newPost, imageBytes: _compressedImageBytes);

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (published) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Your post is live in Whisper Room! 💖'),
            ),
          );
      } else {
        _showError(
          'Could not publish your post. Please check your connection and try again.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showError('Failed to publish post. Please try again.');
    }
  }

  InputDecoration _roundedInputDecoration({
    required String hintText,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: GoogleFonts.inter(
        fontSize: 13.5,
        color: AppColors.textLight,
      ),
      filled: true,
      fillColor: AppColors.pureWhite.withValues(alpha: 0.96),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: AppColors.borderGrey),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: AppColors.borderGrey),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(
          color: AppColors.accentPink,
          width: 1.8,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.creamWhite,
        resizeToAvoidBottomInset: true,
        body: SyncoFloralBackground(
          customFlowers: const [
            SyncoFlowerPlacement(
              assetPath: 'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
              top: 54,
              right: -24,
              size: 82,
              opacity: 0.55,
            ),
          ],
          child: SafeArea(
            child: Column(
              children: [
                // Clean App Bar with Back Button + Serif Heading
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      Material(
                        color: AppColors.pureWhite.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _isSubmitting
                              ? null
                              : () => Navigator.of(context).pop(),
                          child: const SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 18,
                              color: AppColors.textDark,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Share a Whisper',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable Form Body
                Expanded(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. ANONYMOUS TOGGLE CARD
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: AppColors.borderGrey),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: _isAnonymous
                                    ? AppColors.babyPink
                                    : AppColors.paleGreenCard,
                                child: Text(
                                  _isAnonymous ? '🌸' : '✨',
                                  style: const TextStyle(fontSize: 15),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Post Anonymously',
                                      style: GoogleFonts.inter(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                    Text(
                                      _isAnonymous
                                          ? 'Posting as Anonymous'
                                          : 'Posting as ${ref.watch(effectiveUserProfileProvider).username}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        color: AppColors.textMedium,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: _isAnonymous,
                                onChanged: _isSubmitting
                                    ? null
                                    : (val) =>
                                        setState(() => _isAnonymous = val),
                                activeThumbColor: Colors.white,
                                activeTrackColor: AppColors.accentPink,
                                inactiveThumbColor: AppColors.textLight,
                                inactiveTrackColor: AppColors.lightGrey,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 2. TITLE FIELD
                        Text(
                          'Title',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _titleController,
                          enabled: !_isSubmitting,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: _roundedInputDecoration(
                            hintText:
                                'e.g. Gentle tips for bloating, Is this normal?',
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 3. PASTEL CATEGORY CHIPS
                        Text(
                          'Topic',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children:
                              List.generate(_categories.length, (index) {
                            final cat = _categories[index];
                            final isSelected = _selectedCategory == cat;
                            final pastelBg = _pastelChipColors[
                                index % _pastelChipColors.length];
                            return GestureDetector(
                              onTap: _isSubmitting
                                  ? null
                                  : () =>
                                      setState(() => _selectedCategory = cat),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.babyPink
                                      : pastelBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.accentPink
                                        : AppColors.borderGrey,
                                    width: isSelected ? 1.5 : 1.0,
                                  ),
                                ),
                                child: Text(
                                  cat,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: AppColors.textDark,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 18),

                        // 4. THOUGHTS / CONTENT BOX
                        Text(
                          'Your thoughts',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _contentController,
                          enabled: !_isSubmitting,
                          maxLines: 5,
                          minLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: _roundedInputDecoration(
                            hintText:
                                'What’s on your mind? You’re in a safe, supportive space...',
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 5. PHOTO ATTACHMENT (ADD PHOTO + PREVIEW)
                        if (_compressedImageBytes != null) ...[
                          Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(22),
                                child: Image.memory(
                                  _compressedImageBytes!,
                                  width: double.infinity,
                                  height: 200,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 10,
                                right: 10,
                                child: Material(
                                  color: AppColors.textDark
                                      .withValues(alpha: 0.72),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: _removeSelectedImage,
                                    child: const SizedBox(
                                      width: 32,
                                      height: 32,
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                        ],

                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed:
                                    (_isSubmitting || _isProcessingImage)
                                        ? null
                                        : _showImageSourceSheet,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor:
                                      AppColors.pureWhite.withValues(alpha: 0.9),
                                  foregroundColor: AppColors.textDark,
                                  side: const BorderSide(
                                    color: AppColors.borderGrey,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                                icon: _isProcessingImage
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.accentPink,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.add_photo_alternate_outlined,
                                        size: 19,
                                        color: AppColors.accentPink,
                                      ),
                                label: Text(
                                  _compressedImageBytes == null
                                      ? 'Add photo'
                                      : 'Change photo',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _isSubmitting
                                    ? null
                                    : () => setState(
                                          () => _showPollSection =
                                              !_showPollSection,
                                        ),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: _showPollSection
                                      ? AppColors.babyPink
                                      : AppColors.pureWhite
                                          .withValues(alpha: 0.9),
                                  foregroundColor: AppColors.textDark,
                                  side: BorderSide(
                                    color: _showPollSection
                                        ? AppColors.accentPink
                                        : AppColors.borderGrey,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                                icon: const Icon(
                                  Icons.poll_outlined,
                                  size: 19,
                                  color: AppColors.darkGreen,
                                ),
                                label: Text(
                                  _showPollSection ? 'Hide poll' : 'Add poll',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        // 6. OPTIONAL POLL BUILDER
                        if (_showPollSection) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.pureWhite.withValues(alpha: 0.95),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: AppColors.borderGrey),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Poll Options',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ...List.generate(
                                  _pollOptionControllers.length,
                                  (index) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: TextField(
                                            controller:
                                                _pollOptionControllers[index],
                                            enabled: !_isSubmitting,
                                            decoration:
                                                _roundedInputDecoration(
                                              hintText: 'Option ${index + 1}',
                                            ),
                                          ),
                                        ),
                                        if (_pollOptionControllers.length > 2)
                                          IconButton(
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                              color: AppColors.textLight,
                                            ),
                                            onPressed: () =>
                                                _removePollOption(index),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (_pollOptionControllers.length < 6)
                                  TextButton.icon(
                                    onPressed:
                                        _isSubmitting ? null : _addPollOption,
                                    icon: const Icon(
                                      Icons.add_rounded,
                                      size: 18,
                                      color: AppColors.darkGreen,
                                    ),
                                    label: Text(
                                      'Add option',
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.darkGreen,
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

                // Full-width pink pill "Post" button sitting cleanly above the keyboard
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
                  child: SyncoPillButton(
                    label: 'Post',
                    isLoading: _isSubmitting,
                    onPressed: (_isSubmitting || _isProcessingImage)
                        ? null
                        : _publishPost,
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
