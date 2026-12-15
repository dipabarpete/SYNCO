import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/gemini_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../../providers/app_providers.dart';
import '../auth/providers/auth_provider.dart';
import '../onboarding/providers/onboarding_provider.dart';
import 'data/fixed_wellness_plans.dart';
import 'kyra_ai_screen.dart';
import 'models/lab_report_models.dart';
import 'services/ai_analysis_service.dart';

enum _LabFlowStep {
  upload,
  verify,
  summaryAndSafety,
  plan,
}

class LabReportScreen extends ConsumerStatefulWidget {
  final AiAnalysisService? analysisService;

  const LabReportScreen({
    super.key,
    this.analysisService,
  });

  @override
  ConsumerState<LabReportScreen> createState() => _LabReportScreenState();
}

class _LabReportScreenState extends ConsumerState<LabReportScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  late final AiAnalysisService _analysisService;

  _LabFlowStep _step = _LabFlowStep.upload;
  bool _consentGiven = false;
  bool _isExtracting = false;
  bool _isSaving = false;
  String? _errorMessage;

  String _fileName = '';
  String? _reportDate;
  List<LabTestItem> _items = [];

  // Safety & doctor plan answers
  String _pregnancyStatus = 'No';
  bool _hasHeartBpSugar = false;
  bool _heartCleared = false;
  bool _hasInjury = false;
  bool _injuryCleared = false;
  final TextEditingController _medicinesController = TextEditingController();
  final Set<String> _selectedAllergies = {};
  String _foodPreference = 'Vegetarian';
  bool _hasEatingDisorderHistory = false;
  bool? _doctorAdvisedPlan;
  String? _dietAdvised;
  String? _exerciseAdvised;

  ResolvedWellnessPlan? _resolvedPlan;

  @override
  void initState() {
    super.initState();
    _analysisService = widget.analysisService ?? AiAnalysisService();
  }

  @override
  void dispose() {
    _medicinesController.dispose();
    super.dispose();
  }

  bool get _isUnder18 {
    final profile = ref.read(authNotifierProvider).userProfile;
    if (profile != null && profile.age < 18) return true;
    final ageRange = ref.read(onboardingProvider).ageRange ?? '';
    return ageRange.toLowerCase().contains('under 18');
  }

  Future<void> _pickPdf() async {
    if (!_consentGiven) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.bytes == null || file.bytes!.isEmpty) {
        setState(() => _errorMessage = 'Selected PDF is empty or unreadable.');
        return;
      }
      if (file.size > 10 * 1024 * 1024) {
        setState(() => _errorMessage = 'File size exceeds the 10MB limit.');
        return;
      }
      await _extractReport(
        base64Data: base64Encode(file.bytes!),
        mimeType: 'application/pdf',
        fileName: file.name,
      );
    } catch (_) {
      setState(() => _errorMessage = 'Failed to pick PDF file.');
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (!_consentGiven) return;
    try {
      final image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty) {
        setState(() => _errorMessage = 'Selected image is empty.');
        return;
      }
      final ext = image.name.split('.').last.toLowerCase();
      final mime = ext == 'png' ? 'image/png' : 'image/jpeg';
      await _extractReport(
        base64Data: base64Encode(bytes),
        mimeType: mime,
        fileName: image.name,
      );
    } catch (_) {
      setState(() => _errorMessage = 'Failed to pick image.');
    }
  }

  Future<void> _extractReport({
    required String base64Data,
    required String mimeType,
    required String fileName,
  }) async {
    setState(() {
      _isExtracting = true;
      _errorMessage = null;
      _fileName = fileName;
    });

    try {
      final extracted = await _analysisService.extractLabReport(
        fileBase64: base64Data,
        mimeType: mimeType,
      );
      if (!mounted) return;
      setState(() {
        _isExtracting = false;
        _reportDate = extracted.reportDate;
        _items = List<LabTestItem>.from(extracted.items);
        _step = _LabFlowStep.verify;
      });
    } on GeminiConfigException catch (e) {
      if (!mounted) return;
      setState(() {
        _isExtracting = false;
        _errorMessage = e.message;
      });
    } on GeminiApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isExtracting = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isExtracting = false;
        _errorMessage =
            'Could not extract report data right now. You can add rows manually or try again.';
      });
    }
  }

  void _showConsultDialog(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.creamWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.borderGrey),
        ),
        title: Text(
          title,
          style: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
          ),
        ),
        content: Text(
          message,
          style: GoogleFonts.inter(fontSize: 14, color: AppColors.textMedium),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'OK',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteReport(ConfirmedLabReport report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.creamWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.borderGrey),
        ),
        title: Text(
          'Delete Report?',
          style: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
          ),
        ),
        content: Text(
          'Are you sure you want to delete "${report.fileName}"? This cannot be undone.',
          style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textMedium),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: AppColors.textMedium,
              ),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accentCoral,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            child: Text(
              'Delete',
              style: GoogleFonts.inter(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref
          .read(labReportRepositoryProvider)
          .deleteReport(report.id, report.userId);
    }
  }

  void _openSavedReportResult(ConfirmedLabReport report) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _SavedLabResultPage(
          report: report,
          onDelete: () async {
            await _confirmDeleteReport(report);
            if (mounted) Navigator.pop(context);
          },
          onAskKyra: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const KyraAiScreen()),
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmSafetyAndShowPlan() async {
    final safety = LabSafetyAnswers(
      pregnancyStatus: _pregnancyStatus,
      hasHeartBpSugarProblem: _hasHeartBpSugar,
      heartBpSugarClearedByDoctor: _heartCleared,
      hasInjury: _hasInjury,
      injuryClearedByDoctor: _injuryCleared,
      medicines: _medicinesController.text.trim(),
      foodAllergies: _selectedAllergies.toList(),
      foodPreference: _foodPreference,
      hasEatingDisorderHistory: _hasEatingDisorderHistory,
      doctorAdvisedPlan: _doctorAdvisedPlan,
      dietAdvised: _dietAdvised,
      exerciseAdvised: _exerciseAdvised,
    );

    final hasVeryAbnormal =
        _items.any((e) => e.status == RangeStatus.veryAbnormal);

    final plan = FixedWellnessPlans.resolve(
      isUnder18: _isUnder18,
      safety: safety,
      hasVeryAbnormal: hasVeryAbnormal,
    );

    final uid = ref.read(authNotifierProvider).user?.id;
    if (uid != null && uid.isNotEmpty) {
      setState(() => _isSaving = true);
      try {
        final report = ConfirmedLabReport(
          id: 'rep_${DateTime.now().millisecondsSinceEpoch}',
          userId: uid,
          fileName: _fileName.isEmpty ? 'Lab Report' : _fileName,
          reportDate: _reportDate,
          consentGiven: _consentGiven,
          items: _items,
          safetyAnswers: safety,
          createdAt: DateTime.now(),
        );
        await ref.read(labReportRepositoryProvider).saveConfirmedReport(report);
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
    }

    if (!mounted) return;
    setState(() {
      _resolvedPlan = plan;
      _step = _LabFlowStep.plan;
    });

    if (plan.showPregnancyDoctorPopupOnly) {
      _showConsultDialog(
        'Please consult your doctor',
        'Because pregnancy is marked Yes or Not sure, please consult your doctor before following any diet or exercise plan.',
      );
    } else if (plan.showConsultDoctorPopup) {
      _showConsultDialog(
        'Please consult your doctor',
        'Please consult your doctor before starting a diet or exercise plan.',
      );
    } else if (plan.dietConsultPopup || plan.exerciseConsultPopup) {
      final parts = <String>[
        if (plan.dietConsultPopup) 'diet',
        if (plan.exerciseConsultPopup) 'exercise',
      ].join(' and ');
      _showConsultDialog(
        'Please consult your doctor',
        'Since you selected "Not sure" for $parts, please consult your doctor for guidance on that part.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final under18 = _isUnder18;
    final savedReportsAsync = ref.watch(confirmedReportsProvider);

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
              right: -26,
              size: 80,
              opacity: 0.5,
            ),
            SyncoFlowerPlacement(
              assetPath:
                  'assets/flowers/Crayon-Textured Yellow Flower Sticker.png',
              bottom: -20,
              left: -22,
              size: 78,
              opacity: 0.5,
            ),
          ],
          child: SafeArea(
            child: Column(
              children: [
                // Clean App Bar without flowers behind it
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      SyncoBackButton(
                        onTap: () {
                          if (_step == _LabFlowStep.upload) {
                            Navigator.pop(context);
                          } else {
                            setState(() {
                              _step = _LabFlowStep.values[_step.index - 1];
                            });
                          }
                        },
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Lab Report Interpreter',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.playfairDisplay(
                            fontWeight: FontWeight.w700,
                            fontSize: 22,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: under18
                      ? _buildUnder18Blocked()
                      : SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            18,
                            8,
                            18,
                            28 + MediaQuery.paddingOf(context).bottom,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_errorMessage != null) ...[
                                _buildErrorBanner(_errorMessage!),
                                const SizedBox(height: 16),
                              ],
                              if (_step == _LabFlowStep.upload)
                                _buildUploadStep(savedReportsAsync),
                              if (_step == _LabFlowStep.verify)
                                _buildVerifyStep(),
                              if (_step == _LabFlowStep.summaryAndSafety)
                                _buildSummaryAndSafetyStep(),
                              if (_step == _LabFlowStep.plan) _buildPlanStep(),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUnder18Blocked() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.paleGreenCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.borderGrey),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.shield_outlined,
                size: 46,
                color: AppColors.darkGreen,
              ),
              const SizedBox(height: 14),
              Text(
                'Feature unavailable under 18',
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'AI lab report analysis and wellness plans are not available for users under 18. Please review your lab reports directly with your parent/guardian and your doctor.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  color: AppColors.textMedium,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0EE),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.accentCoral.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.accentCoral,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textDark,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _errorMessage = null),
            child: Text(
              'Dismiss',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.accentCoral,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadStep(
    AsyncValue<List<ConfirmedLabReport>> savedReportsAsync,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Understand Your Lab Report',
          style: GoogleFonts.playfairDisplay(
            fontSize: 23,
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Upload a PDF or photo of your lab report. Only you can read or delete your reports.',
          style: GoogleFonts.inter(
            fontSize: 13.5,
            color: AppColors.textMedium,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),

        // Consent Card: soft pale green with rounded pink checkbox
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.paleGreenCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.borderGrey),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadowColor,
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: InkWell(
            onTap: () => setState(() => _consentGiven = !_consentGiven),
            borderRadius: BorderRadius.circular(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: _consentGiven,
                  onChanged: (v) => setState(() => _consentGiven = v ?? false),
                  activeColor: AppColors.accentPink,
                  checkColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                  side: const BorderSide(
                    color: AppColors.accentPink,
                    width: 1.6,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 4),
                    child: Text(
                      'I consent to upload this lab report so values can be extracted for my review and saved privately to my account.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        height: 1.4,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        if (_isExtracting)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.babyPink,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppColors.accentPink.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              children: [
                const CircularProgressIndicator(color: AppColors.accentPink),
                const SizedBox(height: 14),
                Text(
                  'Reading your lab report...',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Extracting test values and reference ranges',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textMedium,
                  ),
                ),
              ],
            ),
          )
        else ...[
          SyncoPillButton(
            label: 'Upload PDF Report',
            trailingIcon: Icons.description_outlined,
            onPressed: _consentGiven ? _pickPdf : null,
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed:
                  _consentGiven ? () => _pickPhoto(ImageSource.gallery) : null,
              icon: const Icon(Icons.photo_library_outlined, size: 19),
              label: Text(
                'Upload Photo of Report',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: _consentGiven
                    ? AppColors.pureWhite.withValues(alpha: 0.92)
                    : AppColors.lightGrey.withValues(alpha: 0.65),
                foregroundColor:
                    _consentGiven ? AppColors.textDark : AppColors.textLight,
                side: BorderSide(
                  color: _consentGiven
                      ? AppColors.borderGrey
                      : AppColors.borderGrey.withValues(alpha: 0.6),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
          if (!_consentGiven) ...[
            const SizedBox(height: 8),
            Center(
              child: Text(
                'Tick consent to continue',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMedium,
                ),
              ),
            ),
          ],
        ],
        const SizedBox(height: 24),

        Text(
          'Your Saved Reports',
          style: GoogleFonts.playfairDisplay(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
          ),
        ),
        const SizedBox(height: 10),
        savedReportsAsync.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(color: AppColors.accentPink),
            ),
          ),
          error: (_, _) => Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0EE),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.accentCoral.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              'Unable to load saved reports right now.',
              style: GoogleFonts.inter(fontSize: 13, color: AppColors.textDark),
            ),
          ),
          data: (reports) {
            if (reports.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.paleGreenCard,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.borderGrey),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.description_outlined,
                      size: 32,
                      color: AppColors.darkGreen,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No saved reports yet',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Confirmed reports you save will appear here for private review.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: AppColors.textMedium,
                      ),
                    ),
                  ],
                ),
              );
            }
            return Column(
              children: reports.map((r) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.borderGrey),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.shadowColor,
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(22),
                    child: InkWell(
                      onTap: () => _openSavedReportResult(r),
                      borderRadius: BorderRadius.circular(22),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: AppColors.babyPink,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.description_outlined,
                                size: 20,
                                color: AppColors.accentPink,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.fileName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${r.items.length} tests${r.reportDate != null ? ' - ${r.reportDate}' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: AppColors.textMedium,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete report',
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: AppColors.accentCoral,
                              ),
                              onPressed: () => _confirmDeleteReport(r),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildVerifyStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '2. Verify Extracted Values',
          style: GoogleFonts.outfit(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Please check each test name, value, unit, range, and date carefully. Unprinted ranges remain blank.',
          style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textMedium),
        ),
        const SizedBox(height: 16),
        if (_items.isEmpty)
          Text(
            'No rows were extracted. Tap "Add test row" to enter values manually.',
            style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMedium),
          ),
        ...List.generate(_items.length, (i) {
          final item = _items[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.borderGrey),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.testName,
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: AppColors.deepRose, size: 20),
                      onPressed: () => setState(() => _items.removeAt(i)),
                    ),
                  ],
                ),
                Text(
                  'Value: ${item.rawValue.isEmpty ? 'Not printed' : item.rawValue} ${item.unit}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  'Range: ${item.rangeText.isEmpty ? 'Not provided (Cannot assess)' : item.rangeText}',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    color: AppColors.textMedium,
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 16),
        _gradientButton(
          label: 'Confirm & See Summary',
          enabled: _items.isNotEmpty,
          onPressed: () => setState(() => _step = _LabFlowStep.summaryAndSafety),
        ),
      ],
    );
  }

  Widget _buildSummaryAndSafetyStep() {
    final hasVeryAbnormal =
        _items.any((e) => e.status == RangeStatus.veryAbnormal);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasVeryAbnormal) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0EE),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.accentCoral),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.accentCoral,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'See your doctor soon — one or more values are very abnormal.',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accentCoral,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Header Card with report name, date, and test count
        _LabReportHeaderCard(
          fileName: _fileName.isEmpty ? 'Lab Report' : _fileName,
          reportDate: _reportDate,
          testCount: _items.length,
        ),
        const SizedBox(height: 14),

        // Summary Strip: Normal (olive), High (coral), Low (orange)
        _LabStatusSummaryStrip(items: _items),
        const SizedBox(height: 16),

        Text(
          'According to this report',
          style: GoogleFonts.playfairDisplay(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Values are compared in code only against this report\'s own printed range. This is not a diagnosis.',
          style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMedium),
        ),
        const SizedBox(height: 12),
        ..._items.map((item) => _LabTestResultCard(item: item)),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.pureWhite.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderGrey),
          ),
          child: Text(
            'For information only, not a medical diagnosis. Please consult your doctor.',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textMedium,
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Safety Questions',
          style: GoogleFonts.playfairDisplay(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
          ),
        ),
        const SizedBox(height: 12),
        _choiceGroup(
          label: 'Are you pregnant?',
          options: const ['No', 'Yes', 'Not sure'],
          selected: _pregnancyStatus,
          onSelect: (v) => setState(() => _pregnancyStatus = v),
        ),
        SwitchListTile(
          value: _hasHeartBpSugar,
          onChanged: (v) => setState(() {
            _hasHeartBpSugar = v;
            if (!v) _heartCleared = false;
          }),
          activeThumbColor: AppColors.softPurple,
          title: const Text('Heart, BP, or blood sugar problem?'),
        ),
        if (_hasHeartBpSugar)
          CheckboxListTile(
            value: _heartCleared,
            onChanged: (v) => setState(() => _heartCleared = v ?? false),
            title: const Text('My doctor has cleared me for exercise'),
          ),
        SwitchListTile(
          value: _hasInjury,
          onChanged: (v) => setState(() {
            _hasInjury = v;
            if (!v) _injuryCleared = false;
          }),
          activeThumbColor: AppColors.softPurple,
          title: const Text('Current injury or physical limitation?'),
        ),
        if (_hasInjury)
          CheckboxListTile(
            value: _injuryCleared,
            onChanged: (v) => setState(() => _injuryCleared = v ?? false),
            title: const Text('My doctor has cleared this injury for exercise'),
          ),
        SwitchListTile(
          value: _hasEatingDisorderHistory,
          onChanged: (v) => setState(() => _hasEatingDisorderHistory = v),
          activeThumbColor: AppColors.softPurple,
          title: const Text('History of an eating disorder?'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _medicinesController,
          decoration: InputDecoration(
            labelText: 'Current medicines (optional)',
            filled: true,
            fillColor: AppColors.pureWhite,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        _choiceGroup(
          label: 'Food preference',
          options: const ['Vegetarian', 'Non-vegetarian'],
          selected: _foodPreference,
          onSelect: (v) => setState(() => _foodPreference = v),
        ),
        Text(
          'Food allergies',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: FixedWellnessPlans.commonAllergies.map((allergy) {
            final selected = _selectedAllergies.contains(allergy);
            return FilterChip(
              label: Text(allergy),
              selected: selected,
              selectedColor: AppColors.softLavender,
              onSelected: (v) => setState(() {
                if (v) {
                  _selectedAllergies.add(allergy);
                } else {
                  _selectedAllergies.remove(allergy);
                }
              }),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text(
          'Has your doctor advised you to follow a diet and exercise plan?',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                label: const Center(child: Text('Yes')),
                selected: _doctorAdvisedPlan == true,
                selectedColor: AppColors.softLavender,
                onSelected: (_) => setState(() => _doctorAdvisedPlan = true),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ChoiceChip(
                label: const Center(child: Text('No')),
                selected: _doctorAdvisedPlan == false,
                selectedColor: AppColors.softLavender,
                onSelected: (_) => setState(() => _doctorAdvisedPlan = false),
              ),
            ),
          ],
        ),
        if (_doctorAdvisedPlan == true) ...[
          const SizedBox(height: 16),
          _choiceGroup(
            label: 'a) Diet advised by your doctor',
            options: FixedWellnessPlans.dietOptions,
            selected: _dietAdvised,
            onSelect: (v) => setState(() => _dietAdvised = v),
          ),
          _choiceGroup(
            label: 'b) Exercise advised by your doctor',
            options: FixedWellnessPlans.exerciseOptions,
            selected: _exerciseAdvised,
            onSelect: (v) => setState(() => _exerciseAdvised = v),
          ),
        ],
        const SizedBox(height: 20),
        _gradientButton(
          label: _isSaving ? 'Saving...' : 'Continue to Plan',
          enabled: _doctorAdvisedPlan != null && !_isSaving,
          onPressed: _confirmSafetyAndShowPlan,
        ),
      ],
    );
  }

  Widget _buildPlanStep() {
    final plan = _resolvedPlan;
    if (plan == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (plan.showSeeDoctorSoonBanner)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: AppColors.deepRose.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.deepRose),
            ),
            child: Text(
              'See your doctor soon — only gentle options are shown.',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.bold,
                color: AppColors.deepRose,
              ),
            ),
          ),
        if (plan.showPregnancyDoctorPopupOnly || plan.showConsultDoctorPopup)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.softPurple),
            ),
            child: Text(
              'Please consult your doctor. No diet or exercise plan is shown.',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
          ),
        if (plan.dietHoldMessage != null) ...[
          _holdCard(plan.dietHoldMessage!),
          const SizedBox(height: 12),
        ],
        if (plan.dietConsultPopup) ...[
          _holdCard('Diet plan paused: Please consult your doctor.'),
          const SizedBox(height: 12),
        ],
        if (plan.dietPlan != null) ...[
          _planCard(plan.dietPlan!),
          const SizedBox(height: 14),
        ],
        if (plan.exerciseHoldMessage != null) ...[
          _holdCard(plan.exerciseHoldMessage!),
          const SizedBox(height: 12),
        ],
        if (plan.exerciseConsultPopup) ...[
          _holdCard('Exercise plan paused: Please consult your doctor.'),
          const SizedBox(height: 12),
        ],
        if (plan.exercisePlan != null) ...[
          _planCard(plan.exercisePlan!),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 16),
        _gradientButton(
          label: 'Ask Kyra About My Report',
          enabled: true,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const KyraAiScreen()),
            );
          },
        ),
      ],
    );
  }

  Widget _holdCard(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.softLavender.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.softPurple.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textDark,
        ),
      ),
    );
  }

  Widget _planCard(PlanSection section) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Lottie placeholder when Lottie JSON asset is absent
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.softLavender,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.spa_rounded,
                  color: AppColors.softPurple,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  section.title,
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...section.bullets.map(
            (b) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                  Expanded(
                    child: Text(
                      b,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        color: AppColors.textDark,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _choiceGroup({
    required String label,
    required List<String> options,
    required String? selected,
    required ValueChanged<String> onSelect,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((opt) {
              final isSel = selected == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSel,
                selectedColor: AppColors.softLavender,
                onSelected: (_) => onSelect(opt),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _gradientButton({
    required String label,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    return SyncoPillButton(
      label: label,
      onPressed: enabled ? onPressed : null,
    );
  }
}

class _LabReportHeaderCard extends StatelessWidget {
  final String fileName;
  final String? reportDate;
  final int testCount;

  const _LabReportHeaderCard({
    required this.fileName,
    required this.reportDate,
    required this.testCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.paleGreenCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.borderGrey),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: AppColors.babyPink,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.description_outlined,
              color: AppColors.accentPink,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fileName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$testCount test${testCount == 1 ? '' : 's'}${reportDate != null && reportDate!.isNotEmpty ? ' · $reportDate' : ''}',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMedium,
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

class _LabStatusSummaryStrip extends StatelessWidget {
  final List<LabTestItem> items;

  const _LabStatusSummaryStrip({required this.items});

  @override
  Widget build(BuildContext context) {
    final normalCount =
        items.where((e) => e.status == RangeStatus.normal).length;
    final highCount = items
        .where(
          (e) =>
              e.status == RangeStatus.high ||
              (e.status == RangeStatus.veryAbnormal &&
                  e.maxRange != null &&
                  (e.value ?? 0) > e.maxRange!),
        )
        .length;
    final lowCount = items
        .where(
          (e) =>
              e.status == RangeStatus.low ||
              (e.status == RangeStatus.veryAbnormal &&
                  e.minRange != null &&
                  (e.value ?? 0) < e.minRange!),
        )
        .length;

    return Row(
      children: [
        Expanded(
          child: _SummaryCountChip(
            label: 'Normal',
            count: normalCount,
            bgColor: AppColors.paleGreenCard,
            accentColor: AppColors.accentOlive,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryCountChip(
            label: 'High',
            count: highCount,
            bgColor: const Color(0xFFFFF0EE),
            accentColor: AppColors.accentCoral,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryCountChip(
            label: 'Low',
            count: lowCount,
            bgColor: const Color(0xFFFFF4E8),
            accentColor: AppColors.accentOrange,
          ),
        ),
      ],
    );
  }
}

class _SummaryCountChip extends StatelessWidget {
  final String label;
  final int count;
  final Color bgColor;
  final Color accentColor;

  const _SummaryCountChip({
    required this.label,
    required this.count,
    required this.bgColor,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: accentColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _LabTestResultCard extends StatelessWidget {
  final LabTestItem item;

  const _LabTestResultCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final status = item.status;
    final isAbnormal = status == RangeStatus.high ||
        status == RangeStatus.low ||
        status == RangeStatus.veryAbnormal;

    final Color pillColor = switch (status) {
      RangeStatus.normal => AppColors.accentOlive,
      RangeStatus.high || RangeStatus.veryAbnormal => AppColors.accentCoral,
      RangeStatus.low => AppColors.accentOrange,
      RangeStatus.cannotAssess => AppColors.textMedium,
    };

    final Color cardBg = switch (status) {
      RangeStatus.veryAbnormal || RangeStatus.high => const Color(0xFFFFF5F4),
      RangeStatus.low => const Color(0xFFFFF7EE),
      RangeStatus.normal || RangeStatus.cannotAssess => AppColors.pureWhite,
    };

    final hasRange = item.minRange != null &&
        item.maxRange != null &&
        item.value != null &&
        item.maxRange! > item.minRange!;

    double? markerFraction;
    if (hasRange) {
      final span = item.maxRange! - item.minRange!;
      markerFraction = ((item.value! - item.minRange!) / span).clamp(0.0, 1.0);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isAbnormal
              ? pillColor.withValues(alpha: 0.35)
              : AppColors.borderGrey,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.testName,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: pillColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  item.summaryLabel,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: pillColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${item.rawValue.isEmpty ? '--' : item.rawValue} ${item.unit}'.trim(),
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          if (hasRange && markerFraction != null) ...[
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final trackW = constraints.maxWidth;
                final dotLeft = (trackW - 12) * markerFraction!;
                return SizedBox(
                  height: 14,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: AppColors.lightGrey,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      Positioned(
                        left: dotLeft,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: pillColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 4),
            Text(
              'Reference range: ${item.rangeText}',
              style: GoogleFonts.inter(
                fontSize: 11.5,
                color: AppColors.textMedium,
              ),
            ),
          ],
          if (isAbnormal) ...[
            const SizedBox(height: 6),
            Text(
              item.summaryLabel,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textMedium,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SavedLabResultPage extends StatelessWidget {
  final ConfirmedLabReport report;
  final VoidCallback onDelete;
  final VoidCallback onAskKyra;

  const _SavedLabResultPage({
    required this.report,
    required this.onDelete,
    required this.onAskKyra,
  });

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.creamWhite,
        body: SyncoFloralBackground(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      const SyncoBackButton(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Lab Report Result',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      8,
                      18,
                      28 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _LabReportHeaderCard(
                          fileName: report.fileName,
                          reportDate: report.reportDate,
                          testCount: report.items.length,
                        ),
                        const SizedBox(height: 14),
                        _LabStatusSummaryStrip(items: report.items),
                        const SizedBox(height: 16),
                        ...report.items.map(
                          (item) => _LabTestResultCard(item: item),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.borderGrey),
                          ),
                          child: Text(
                            'For information only, not a medical diagnosis. Please consult your doctor.',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.textMedium,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        SyncoPillButton(
                          label: 'Ask Kyra About This Report',
                          onPressed: onAskKyra,
                        ),
                        const SizedBox(height: 10),
                        SyncoSecondaryPillButton(
                          label: 'Delete Report',
                          onPressed: onDelete,
                        ),
                      ],
                    ),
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
