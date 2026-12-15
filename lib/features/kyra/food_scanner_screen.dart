import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/gemini_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import 'services/ai_analysis_service.dart';

class FoodScannerScreen extends StatefulWidget {
  const FoodScannerScreen({super.key});

  @override
  State<FoodScannerScreen> createState() => _FoodScannerScreenState();
}

class _FoodScannerScreenState extends State<FoodScannerScreen>
    with SingleTickerProviderStateMixin {
  String? _imageBase64;
  Uint8List? _imageBytes;
  bool _isLoading = false;
  bool _hasError = false;
  String? _analysisResult;
  final AiAnalysisService _apiService = AiAnalysisService();
  final ImagePicker _picker = ImagePicker();

  // One controller only (the earlier version declared it twice).
  late final AnimationController _scanLine;

  @override
  void initState() {
    super.initState();
    _scanLine = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _scanLine.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        imageQuality: 80,
      );
      if (image != null) {
        setState(() {
          _isLoading = true;
          _hasError = false;
          _analysisResult = null;
        });
        final bytes = await image.readAsBytes();
        if (!mounted) return;
        setState(() {
          _imageBytes = bytes;
          _imageBase64 = base64Encode(bytes);
        });
        await _analyzeFood();
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      final isDenied = e.code.toLowerCase().contains('denied') ||
          e.code.toLowerCase().contains('permission');
      setState(() {
        _isLoading = false;
        _hasError = true;
        _analysisResult = isDenied
            ? 'Camera or photo permission was denied. Please allow access in your device settings to scan food.'
            : 'Could not open the camera or gallery. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
        _analysisResult = 'Could not capture that photo. Please try again.';
      });
    }
  }

  Future<void> _analyzeFood() async {
    if (_imageBase64 == null) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
      _analysisResult = null;
    });

    final buffer = StringBuffer();
    try {
      await for (final chunk in _apiService.streamFoodAnalysis(
        _imageBase64!,
        'Analyze this food briefly for PCOS & cycle nutrition.',
      )) {
        buffer.write(chunk);
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _hasError = false;
          _analysisResult = buffer.toString();
        });
      }
      if (mounted && _analysisResult != null && _analysisResult!.isNotEmpty) {
        _openResultSheet();
      }
    } on GeminiConfigException catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
          _analysisResult = e.message;
        });
      }
    } on GeminiApiException catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
          _analysisResult = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
          _analysisResult =
              'Unable to analyze this meal right now. Please try again.';
        });
      }
    }
  }

  void _openResultSheet() {
    if (_analysisResult == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FoodResultSheet(
        imageBytes: _imageBytes,
        analysisText: _analysisResult!,
        hasError: _hasError,
        onRetry: _imageBase64 != null ? _analyzeFood : null,
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          const SyncoBackButton(),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Food Scanner',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.playfairDisplay(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          Material(
            color: AppColors.pureWhite.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              onTap:
                  _isLoading ? null : () => _pickImage(ImageSource.gallery),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.borderGrey),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.photo_library_outlined,
                      size: 16,
                      color: AppColors.darkGreen,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Gallery',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkGreen,
                      ),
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

  /// Small, compact scan box with a gentle breathing + scan-line animation.
  Widget _buildScanBox(double boxSize) {
    return AnimatedBuilder(
      animation: _scanLine,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_scanLine.value);
        final scale = 1.0 + 0.012 * math.sin(t * math.pi);
        final showLine = _imageBytes == null || _isLoading;

        return Transform.scale(
          scale: scale,
          child: SizedBox(
            width: boxSize,
            height: boxSize,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Soft card behind the content
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: AppColors.borderGrey),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.accentPink.withValues(alpha: 0.16),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                ),

                // Content: photo or friendly placeholder
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_imageBytes != null)
                          Image.memory(_imageBytes!, fit: BoxFit.cover)
                        else
                          Container(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                colors: [
                                  AppColors.babyPink.withValues(alpha: 0.5),
                                  AppColors.creamWhite,
                                ],
                              ),
                            ),
                            child: Center(
                              child: Image.asset(
                                'assets/ICONS/food_scanner.png',
                                width: boxSize * 0.42,
                                height: boxSize * 0.42,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    const Icon(
                                  Icons.restaurant_rounded,
                                  size: 52,
                                  color: AppColors.accentPink,
                                ),
                              ),
                            ),
                          ),
                        if (_imageBytes != null)
                          Container(
                            color: Colors.black
                                .withValues(alpha: _isLoading ? 0.22 : 0.05),
                          ),
                        if (_isLoading)
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.creamWhite
                                    .withValues(alpha: 0.95),
                                borderRadius: BorderRadius.circular(999),
                                border:
                                    Border.all(color: AppColors.borderGrey),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.accentPink,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Analyzing...',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Animated pink scan line inside the box
                if (showLine)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 30,
                    ),
                    child: Align(
                      alignment: Alignment(0, -1.0 + 2.0 * t),
                      child: Container(
                        height: 2.5,
                        decoration: BoxDecoration(
                          color: AppColors.accentPink,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  AppColors.accentPink.withValues(alpha: 0.6),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Corner brackets
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: CustomPaint(
                    painter: _CornerBracketsPainter(
                      color: AppColors.accentPink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomPreviewCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      child: Material(
        color: _hasError ? const Color(0xFFFFF0EE) : AppColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: _openResultSheet,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: _hasError
                    ? AppColors.accentCoral.withValues(alpha: 0.45)
                    : AppColors.borderGrey,
              ),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.shadowColor,
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 3.5,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: AppColors.borderGrey,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 52,
                        height: 52,
                        color: AppColors.babyPink,
                        child: _imageBytes != null
                            ? Image.memory(_imageBytes!, fit: BoxFit.cover)
                            : const Icon(
                                Icons.restaurant_rounded,
                                color: AppColors.accentPink,
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _hasError ? 'Scan Notice' : 'Meal Analysis Ready',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _hasError
                                  ? AppColors.accentCoral
                                      .withValues(alpha: 0.14)
                                  : AppColors.paleGreenCard,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _hasError ? 'Tap for details' : 'Tap to open report',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _hasError
                                    ? AppColors.accentCoral
                                    : AppColors.darkGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.keyboard_arrow_up_rounded,
                      color: AppColors.textDark,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCaptureButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
      child: GestureDetector(
        onTap: _isLoading ? null : () => _pickImage(ImageSource.camera),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: _isLoading ? 0.55 : 1.0,
          child: Container(
            width: 74,
            height: 74,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.pureWhite,
              border: Border.all(color: AppColors.accentPink, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: AppColors.accentPink.withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [AppColors.blushPinkLight, AppColors.accentPink],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                color: AppColors.textDark,
                size: 28,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasResult = _analysisResult != null && _analysisResult!.isNotEmpty;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final boxSize = math.min(screenWidth * 0.68, 270.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.creamWhite,
        body: SyncoFloralBackground(
          customFlowers: const [
            SyncoFlowerPlacement(
              assetPath: 'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
              top: 66,
              right: -28,
              size: 82,
              opacity: 0.45,
            ),
            SyncoFlowerPlacement(
              assetPath:
                  'assets/flowers/Crayon-Textured Yellow Flower Sticker.png',
              bottom: -20,
              left: -22,
              size: 78,
              opacity: 0.45,
            ),
          ],
          child: SafeArea(
            child: Column(
              children: [
                _buildTopBar(),

                // Compact scan box centred in the free space
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildScanBox(boxSize),
                          const SizedBox(height: 18),
                          Text(
                            'Point at your food or its label',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                AnimatedSize(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  child: hasResult && !_isLoading
                      ? _buildBottomPreviewCard()
                      : const SizedBox(width: double.infinity),
                ),

                _buildCaptureButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CornerBracketsPainter extends CustomPainter {
  final Color color;

  const _CornerBracketsPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    const len = 26.0;
    const r = 14.0;
    final w = size.width;
    final h = size.height;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(len, 0),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(w - len, 0)
        ..lineTo(w - r, 0)
        ..quadraticBezierTo(w, 0, w, r)
        ..lineTo(w, len),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, h - len)
        ..lineTo(0, h - r)
        ..quadraticBezierTo(0, h, r, h)
        ..lineTo(len, h),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(w - len, h)
        ..lineTo(w - r, h)
        ..quadraticBezierTo(w, h, w, h - r)
        ..lineTo(w, h - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CornerBracketsPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _FoodResultSheet extends StatelessWidget {
  final Uint8List? imageBytes;
  final String analysisText;
  final bool hasError;
  final VoidCallback? onRetry;

  const _FoodResultSheet({
    required this.imageBytes,
    required this.analysisText,
    required this.hasError,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: AppColors.creamWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderGrey,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (imageBytes != null) ...[
                Container(
                  width: double.infinity,
                  height: 200,
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.borderGrey),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.shadowColor,
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Image.memory(imageBytes!, fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      hasError ? 'Could Not Analyze' : 'Meal Report',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: hasError
                          ? AppColors.accentCoral.withValues(alpha: 0.14)
                          : AppColors.babyPink,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      hasError ? 'Error' : 'PCOS Nutrition',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: hasError
                            ? AppColors.accentCoral
                            : AppColors.textDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (!hasError) ..._buildParsedNutritionSections(analysisText),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: hasError
                      ? const Color(0xFFFFF0EE)
                      : AppColors.paleGreenCard,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: hasError
                        ? AppColors.accentCoral.withValues(alpha: 0.35)
                        : AppColors.borderGrey,
                  ),
                ),
                child: Text(
                  analysisText,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textDark,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 18),

              if (hasError && onRetry != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SyncoSecondaryPillButton(
                    label: 'Retry Analysis',
                    onPressed: () {
                      Navigator.pop(context);
                      onRetry!();
                    },
                  ),
                ),

              SyncoPillButton(
                label: 'Scan Another Meal',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Extracts only real nutrient numbers mentioned in [text] (never invents
  /// values) to display Negatives (coral) and Positives (olive) progress bars.
  List<Widget> _buildParsedNutritionSections(String text) {
    final negatives = <({String label, String value, double ratio})>[];
    final positives = <({String label, String value, double ratio})>[];

    void tryAdd(
      RegExp pattern,
      String label,
      double dailyMax,
      List<({String label, String value, double ratio})> target,
    ) {
      final match = pattern.firstMatch(text);
      if (match == null) return;
      final numStr = match.group(1);
      final unit = match.group(2) ?? '';
      final val = double.tryParse(numStr ?? '');
      if (val == null || val <= 0) return;
      target.add((
        label: label,
        value: '$numStr$unit',
        ratio: (val / dailyMax).clamp(0.08, 1.0),
      ));
    }

    tryAdd(
      RegExp(r'(?:added\s+)?sugars?\s*[:\-]?\s*(\d+(?:\.\d+)?)\s*(g|mg)?',
          caseSensitive: false),
      'Sugar',
      50,
      negatives,
    );
    tryAdd(
      RegExp(
          r'(?:sat(?:urated)?\s*fat|fats?)\s*[:\-]?\s*(\d+(?:\.\d+)?)\s*(g|mg)?',
          caseSensitive: false),
      'Fats',
      65,
      negatives,
    );
    tryAdd(
      RegExp(r'sodium\s*[:\-]?\s*(\d+(?:\.\d+)?)\s*(mg|g)?',
          caseSensitive: false),
      'Sodium',
      2300,
      negatives,
    );
    tryAdd(
      RegExp(r'cholesterol\s*[:\-]?\s*(\d+(?:\.\d+)?)\s*(mg|g)?',
          caseSensitive: false),
      'Cholesterol',
      300,
      negatives,
    );

    tryAdd(
      RegExp(r'proteins?\s*[:\-]?\s*(\d+(?:\.\d+)?)\s*(g|mg)?',
          caseSensitive: false),
      'Protein',
      50,
      positives,
    );
    tryAdd(
      RegExp(r'fib(?:er|re)\s*[:\-]?\s*(\d+(?:\.\d+)?)\s*(g|mg)?',
          caseSensitive: false),
      'Fiber',
      28,
      positives,
    );
    tryAdd(
      RegExp(r'(?:calories|energy)\s*[:\-]?\s*(\d+(?:\.\d+)?)\s*(kcal|cal)?',
          caseSensitive: false),
      'Energy',
      2000,
      positives,
    );

    if (negatives.isEmpty && positives.isEmpty) return const [];

    return [
      if (negatives.isNotEmpty) ...[
        _NutrientBarsSection(
          title: 'Negatives',
          barColor: AppColors.accentCoral,
          items: negatives,
        ),
        const SizedBox(height: 12),
      ],
      if (positives.isNotEmpty) ...[
        _NutrientBarsSection(
          title: 'Positives',
          barColor: AppColors.accentOlive,
          items: positives,
        ),
        const SizedBox(height: 14),
      ],
    ];
  }
}

class _NutrientBarsSection extends StatelessWidget {
  final String title;
  final Color barColor;
  final List<({String label, String value, double ratio})> items;

  const _NutrientBarsSection({
    required this.title,
    required this.barColor,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  items[i].label,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  items[i].value,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: items[i].ratio,
                minHeight: 7,
                backgroundColor: AppColors.lightGrey,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
          ],
        ],
      ),
    );
  }
}