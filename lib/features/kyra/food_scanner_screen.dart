import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/gemini_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../../models/cycle_data.dart';
import '../../providers/app_providers.dart';
import '../auth/providers/auth_provider.dart';
import 'models/food_analysis_result.dart';
import 'models/lab_report_models.dart';
import 'services/ai_analysis_service.dart';
import 'widgets/ai_response_widgets.dart';

Uint8List _compressFoodImageBytes(Uint8List rawBytes) {
  try {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return rawBytes;
    final needsResize = decoded.width > 1024 || decoded.height > 1024;
    final resized = needsResize
        ? img.copyResize(
            decoded,
            width: decoded.width >= decoded.height ? 1024 : null,
            height: decoded.height > decoded.width ? 1024 : null,
          )
        : decoded;
    return Uint8List.fromList(img.encodeJpg(resized, quality: 80));
  } catch (_) {
    return rawBytes;
  }
}

class _FoodScanSheetState {
  final bool isLoading;
  final FoodAnalysisResult? result;
  final String? errorMessage;

  const _FoodScanSheetState({
    this.isLoading = false,
    this.result,
    this.errorMessage,
  });
}

class FoodScannerScreen extends ConsumerStatefulWidget {
  const FoodScannerScreen({super.key});

  @override
  ConsumerState<FoodScannerScreen> createState() => _FoodScannerScreenState();
}

class _FoodScannerScreenState extends ConsumerState<FoodScannerScreen>
    with SingleTickerProviderStateMixin {
  String? _imageBase64;
  Uint8List? _imageBytes;
  bool _isLoading = false;
  bool _hasError = false;
  String? _errorMessage;
  FoodAnalysisResult? _structuredResult;
  bool _isSheetOpen = false;
  final ValueNotifier<_FoodScanSheetState> _sheetNotifier = ValueNotifier(
    const _FoodScanSheetState(),
  );
  final AiAnalysisService _apiService = AiAnalysisService();
  final ImagePicker _picker = ImagePicker();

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
    _sheetNotifier.dispose();
    super.dispose();
  }

  FoodUserContext _buildUserContext() {
    final reports =
        ref.read(confirmedReportsProvider).valueOrNull ??
        const <ConfirmedLabReport>[];
    final latestReport = reports.isNotEmpty ? reports.first : null;
    final cycle = ref.read(cycleDataProvider);
    final profile = ref.read(authNotifierProvider).userProfile;
    final safety = latestReport?.safetyAnswers;

    final dietPref = safety?.foodPreference;
    final allergies = safety != null && safety.foodAllergies.isNotEmpty
        ? safety.foodAllergies.join(', ')
        : null;

    return FoodUserContext(
      latestReport: latestReport,
      cyclePhase: cycle.currentPhase.displayName,
      cycleDay: cycle.currentDayOfCycle,
      pcosStatus: profile?.diagnosisStatus.name,
      dietPreference: dietPref,
      foodAllergies: allergies,
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        imageQuality: 80,
      );
      if (image != null) {
        if (!mounted) return;
        setState(() {
          _isLoading = true;
          _hasError = false;
          _errorMessage = null;
          _structuredResult = null;
        });
        final rawBytes = await image.readAsBytes();
        final bytes = rawBytes.lengthInBytes > 320 * 1024
            ? await compute(_compressFoodImageBytes, rawBytes)
            : rawBytes;
        if (!mounted) return;
        setState(() {
          _imageBytes = bytes;
          _imageBase64 = base64Encode(bytes);
        });
        _sheetNotifier.value = const _FoodScanSheetState(isLoading: true);
        _openResultSheet();
        await _analyzeFood();
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      final isDenied =
          e.code.toLowerCase().contains('denied') ||
          e.code.toLowerCase().contains('permission');
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = isDenied
            ? 'Camera or photo permission was denied. Please allow access in your device settings to scan food.'
            : 'Could not open the camera or gallery. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = 'Could not capture that photo. Please try again.';
      });
    }
  }

  Future<void> _analyzeFood() async {
    if (_imageBase64 == null) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
      _errorMessage = null;
      _structuredResult = null;
    });
    _sheetNotifier.value = const _FoodScanSheetState(isLoading: true);

    try {
      final result = await _apiService.analyzeFoodStructured(
        imageBase64: _imageBase64!,
        userContext: _buildUserContext(),
      );
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = false;
        _structuredResult = result;
      });
      _sheetNotifier.value = _FoodScanSheetState(result: result);
    } on GeminiConfigException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = e.message;
      });
      _sheetNotifier.value = _FoodScanSheetState(errorMessage: e.message);
    } on GeminiApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = e.message;
      });
      _sheetNotifier.value = _FoodScanSheetState(errorMessage: e.message);
    } catch (_) {
      if (!mounted) return;
      const msg = 'Unable to analyze this meal right now. Please try again.';
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = msg;
      });
      _sheetNotifier.value = const _FoodScanSheetState(errorMessage: msg);
    }
  }

  void _openResultSheet() {
    if (_isSheetOpen) return;
    _isSheetOpen = true;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FoodResultSheet(
        imageBytes: _imageBytes,
        stateListenable: _sheetNotifier,
        onRetry: _imageBase64 != null ? _analyzeFood : null,
      ),
    ).whenComplete(() {
      _isSheetOpen = false;
    });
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
              onTap: _isLoading ? null : () => _pickImage(ImageSource.gallery),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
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
                            color: Colors.black.withValues(
                              alpha: _isLoading ? 0.22 : 0.05,
                            ),
                          ),
                        if (_isLoading)
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.creamWhite.withValues(
                                  alpha: 0.95,
                                ),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: AppColors.borderGrey),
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
                              color: AppColors.accentPink.withValues(
                                alpha: 0.6,
                              ),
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
                            _hasError
                                ? 'Scan Notice'
                                : (_structuredResult?.foodName ??
                                      'Meal Analysis Ready'),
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
                                  ? AppColors.accentCoral.withValues(
                                      alpha: 0.14,
                                    )
                                  : AppColors.paleGreenCard,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _hasError
                                  ? 'Tap for details'
                                  : 'Tap to open report',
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
    final hasResult =
        _structuredResult != null ||
        (_hasError && _errorMessage != null && _errorMessage!.isNotEmpty);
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

class FoodResultSheet extends StatelessWidget {
  final Uint8List? imageBytes;
  final ValueListenable<_FoodScanSheetState> stateListenable;
  final VoidCallback? onRetry;

  const FoodResultSheet({
    super.key,
    required this.imageBytes,
    required this.stateListenable,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.90,
      ),
      decoration: const BoxDecoration(
        color: AppColors.creamWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: ValueListenableBuilder<_FoodScanSheetState>(
          valueListenable: stateListenable,
          builder: (context, sheetState, _) {
            return SingleChildScrollView(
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
                  if (sheetState.isLoading)
                    _FoodSkeletonLoader(imageBytes: imageBytes)
                  else if (sheetState.errorMessage != null)
                    _FoodErrorView(
                      imageBytes: imageBytes,
                      message: sheetState.errorMessage!,
                      onRetry: onRetry,
                    )
                  else if (sheetState.result != null &&
                      !sheetState.result!.isFood)
                    _FoodErrorView(
                      imageBytes: imageBytes,
                      title: 'Could not detect food, try again',
                      message:
                          'Please point the camera at a meal, snack, or nutrition label and try scanning again.',
                      onRetry: onRetry,
                    )
                  else if (sheetState.result != null)
                    _FoodStructuredResultView(
                      imageBytes: imageBytes,
                      result: sheetState.result!,
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FoodSkeletonLoader extends StatelessWidget {
  final Uint8List? imageBytes;

  const _FoodSkeletonLoader({required this.imageBytes});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (imageBytes != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.memory(
                  imageBytes!,
                  width: 68,
                  height: 68,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Analyzing your meal...',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGreen,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Checking nutrition against your profile',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.textMedium,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Shimmer.fromColors(
          baseColor: AppColors.babyPink.withValues(alpha: 0.45),
          highlightColor: AppColors.pureWhite,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 160,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                height: 54,
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                height: 118,
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.5,
                children: List.generate(
                  6,
                  (_) => Container(
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FoodErrorView extends StatelessWidget {
  final Uint8List? imageBytes;
  final String title;
  final String message;
  final VoidCallback? onRetry;

  const _FoodErrorView({
    required this.imageBytes,
    this.title = 'Could Not Analyze',
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (imageBytes != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.memory(
              imageBytes!,
              width: double.infinity,
              height: 160,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 16),
        ],
        Text(
          title,
          style: GoogleFonts.playfairDisplay(
            fontSize: 23,
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
          ),
        ),
        const SizedBox(height: 12),
        AiResponseCard(
          backgroundColor: const Color(0xFFFFF0EE),
          borderColor: AppColors.accentCoral.withValues(alpha: 0.35),
          child: Text(
            message,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              color: AppColors.textDark,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (onRetry != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SyncoSecondaryPillButton(
              label: 'Retry Analysis',
              onPressed: onRetry,
            ),
          ),
        SyncoPillButton(
          label: 'Scan Another Meal',
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

class _FoodStructuredResultView extends StatelessWidget {
  final Uint8List? imageBytes;
  final FoodAnalysisResult result;

  const _FoodStructuredResultView({
    required this.imageBytes,
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    final nutrition = result.nutrition;
    final tiles = [
      (
        label: 'Calories',
        value: nutrition.calories,
        bg: const Color(0xFFFDF0F4),
      ),
      (label: 'Protein', value: nutrition.protein, bg: const Color(0xFFF3F7EC)),
      (label: 'Carbs', value: nutrition.carbs, bg: const Color(0xFFFFF4E8)),
      (label: 'Sugar', value: nutrition.sugar, bg: const Color(0xFFFFECEA)),
      (label: 'Fat', value: nutrition.fat, bg: const Color(0xFFFFF7E5)),
      (label: 'Fiber', value: nutrition.fiber, bg: const Color(0xFFEAF5EA)),
      (label: 'Sodium', value: nutrition.sodium, bg: const Color(0xFFF4F1FB)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Food thumbnail + name + verdict pill + one-line reason + description
        _StaggeredFadeSlide(
          delayMs: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (imageBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Image.memory(
                        imageBytes!,
                        width: 68,
                        height: 68,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          result.foodName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        const SizedBox(height: 8),
                        VerdictPill(verdict: result.verdict),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                result.verdictReason,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkGreen,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                result.description,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  color: AppColors.textDark,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. Why this is for you
        if (result.whyForYou.isNotEmpty) ...[
          _StaggeredFadeSlide(
            delayMs: 80,
            child: AiResponseCard(
              title: 'Why this is for you',
              backgroundColor: AppColors.paleGreenCard,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < result.whyForYou.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Icon(
                            Icons.circle,
                            size: 6,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            result.whyForYou[i],
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              color: AppColors.textDark,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 3. Nutrition grid
        _StaggeredFadeSlide(
          delayMs: 150,
          child: AiResponseCard(
            title: 'Nutrition breakdown',
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: tiles.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.45,
              ),
              itemBuilder: (_, i) => NutritionTile(
                label: tiles[i].label,
                value: tiles[i].value,
                backgroundColor: tiles[i].bg,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 4. Portion & Make it healthier
        _StaggeredFadeSlide(
          delayMs: 210,
          child: AiResponseCard(
            title: 'Make it healthier',
            backgroundColor: AppColors.pureWhite,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.babyPink,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.pie_chart_outline_rounded,
                        size: 15,
                        color: AppColors.accentPink,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Portion: ${result.portion}',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (result.healthierWay.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (int i = 0; i < result.healthierWay.length; i++) ...[
                    if (i > 0) const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Icon(
                            Icons.circle,
                            size: 6,
                            color: AppColors.accentPink,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            result.healthierWay[i],
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              color: AppColors.textDark,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
                if (result.tip.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    result.tip,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppColors.textMedium,
                      height: 1.45,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        // 5. Better alternatives
        if (result.betterAlternatives.isNotEmpty) ...[
          const SizedBox(height: 14),
          _StaggeredFadeSlide(
            delayMs: 260,
            child: AiResponseCard(
              title: 'Better alternatives',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: result.betterAlternatives
                    .map(
                      (alt) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF4E8),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.accentOrange.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: Text(
                          alt,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        ],

        const SizedBox(height: 14),
        Text(
          'Informational only. Consult your doctor for medical advice.',
          style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMedium),
        ),
        const SizedBox(height: 16),
        SyncoPillButton(
          label: 'Scan Another Meal',
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

class _StaggeredFadeSlide extends StatelessWidget {
  final int delayMs;
  final Widget child;

  const _StaggeredFadeSlide({required this.delayMs, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 10),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
