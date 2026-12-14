import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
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
                fontWeight: FontWeight.bold,
                color: AppColors.softPurple,
              ),
            ),
          ),
        ],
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

    return SyncoFloralBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Center(
              child: SyncoBackButton(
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
            ),
          ),
          title: Text(
            'Lab Report Interpreter',
            style: GoogleFonts.playfairDisplay(
              fontWeight: FontWeight.bold,
              fontSize: 21,
              color: AppColors.textDark,
            ),
          ),
        ),
        body: SafeArea(
          child: under18
              ? _buildUnder18Blocked()
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_errorMessage != null) ...[
                        _buildErrorBanner(_errorMessage!),
                        const SizedBox(height: 16),
                      ],
                      if (_step == _LabFlowStep.upload)
                        _buildUploadStep(savedReportsAsync),
                      if (_step == _LabFlowStep.verify) _buildVerifyStep(),
                      if (_step == _LabFlowStep.summaryAndSafety)
                        _buildSummaryAndSafetyStep(),
                      if (_step == _LabFlowStep.plan) _buildPlanStep(),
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
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppColors.softPurple.withValues(alpha: 0.2),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.shield_outlined,
                size: 48,
                color: AppColors.softPurple,
              ),
              const SizedBox(height: 14),
              Text(
                'Feature unavailable under 18',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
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
        color: AppColors.deepRose.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.deepRose.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.deepRose),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.deepRose,
                fontWeight: FontWeight.w500,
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
          '1. Upload Your Lab Report',
          style: GoogleFonts.outfit(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Upload a PDF or photo of your lab report. Only you can read or delete your reports.',
          style: GoogleFonts.inter(
            fontSize: 13.5,
            color: AppColors.textMedium,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderGrey),
          ),
          child: CheckboxListTile(
            value: _consentGiven,
            onChanged: (v) => setState(() => _consentGiven = v ?? false),
            activeColor: AppColors.softPurple,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(
              'I consent to upload this lab report so values can be extracted for my review and saved privately to my account.',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textDark,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_isExtracting)
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: CircularProgressIndicator(color: AppColors.softPurple),
            ),
          )
        else ...[
          _gradientButton(
            label: 'Upload PDF Report',
            enabled: _consentGiven,
            onPressed: _pickPdf,
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed:
                  _consentGiven ? () => _pickPhoto(ImageSource.gallery) : null,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Upload Photo of Report'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.softPurple,
                side: const BorderSide(color: AppColors.softPurple),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        Text(
          'Your Saved Reports',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 10),
        savedReportsAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.softPurple),
          ),
          error: (_, _) => Text(
            'Unable to load saved reports.',
            style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMedium),
          ),
          data: (reports) {
            if (reports.isEmpty) {
              return Text(
                'No confirmed reports saved yet.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textMedium,
                ),
              );
            }
            return Column(
              children: reports.map((r) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderGrey),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.description_outlined,
                        color: AppColors.softPurple,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.fileName,
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textDark,
                              ),
                            ),
                            Text(
                              '${r.items.length} tests${r.reportDate != null ? ' • ${r.reportDate}' : ''}',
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
                          color: AppColors.deepRose,
                        ),
                        onPressed: () {
                          ref
                              .read(labReportRepositoryProvider)
                              .deleteReport(r.id, r.userId);
                        },
                      ),
                    ],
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
              color: AppColors.deepRose.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.deepRose),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: AppColors.deepRose),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'See your doctor soon — one or more values are very abnormal.',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.deepRose,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        Text(
          'According to this report',
          style: GoogleFonts.outfit(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Values are compared in code only against this report\'s own printed range. This is not a diagnosis.',
          style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMedium),
        ),
        const SizedBox(height: 12),
        ..._items.map((item) {
          final status = item.status;
          final Color badgeColor = switch (status) {
            RangeStatus.veryAbnormal => AppColors.deepRose,
            RangeStatus.high || RangeStatus.low => Colors.orange.shade800,
            RangeStatus.normal => AppColors.confirmedGreen,
            RangeStatus.cannotAssess => AppColors.textMedium,
          };
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderGrey),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${item.testName}: ${item.rawValue} ${item.unit}',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                Text(
                  item.summaryLabel,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 22),
        Text(
          '4. Safety Questions',
          style: GoogleFonts.outfit(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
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
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: enabled ? AppColors.primaryGradient : null,
          color: enabled ? null : AppColors.softLavender,
        ),
        child: ElevatedButton(
          onPressed: enabled ? onPressed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
              color: enabled ? Colors.white : AppColors.textLight,
            ),
          ),
        ),
      ),
    );
  }
}
