import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../../models/user_profile.dart';
import '../../providers/app_providers.dart';
import '../auth/providers/auth_provider.dart';
import 'providers/dashboard_provider.dart';
import 'widgets/profile_shared_widgets.dart';

/// Initial values passed into [EditProfileScreen] from [UserProfileScreen].
class EditableProfileData {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final int? age;
  final String avatarUrl;
  final PcosDiagnosisStatus pcosStatus;
  final int? usualCycleLength;
  final bool? isCycleRegular;
  final DateTime? lastPeriodStart;
  final int? lastPeriodDuration;
  final bool hasLegacyUsernameKey;

  const EditableProfileData({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.age,
    required this.avatarUrl,
    required this.pcosStatus,
    required this.usualCycleLength,
    required this.isCycleRegular,
    required this.lastPeriodStart,
    required this.lastPeriodDuration,
    this.hasLegacyUsernameKey = false,
  });
}

class EditProfileScreen extends ConsumerStatefulWidget {
  final EditableProfileData initialData;

  /// Optional test hook to intercept Firestore persistence.
  final Future<void> Function(
    Map<String, dynamic> changedFields,
    UserProfile updatedLocalProfile,
  )? onSaveOverride;

  const EditProfileScreen({
    super.key,
    required this.initialData,
    this.onSaveOverride,
  });

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _cycleLengthCtrl;
  late final TextEditingController _periodDurationCtrl;

  late String _selectedAvatar;
  late PcosDiagnosisStatus _pcosStatus;
  late bool? _isCycleRegular;
  late DateTime? _lastPeriodStart;

  bool _isSaving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final d = widget.initialData;
    _nameCtrl = TextEditingController(
      text: (d.name == 'SYNCO User' || d.name == 'User') ? '' : d.name,
    );
    _phoneCtrl = TextEditingController(text: d.phone);
    _ageCtrl = TextEditingController(text: d.age?.toString() ?? '');
    _cycleLengthCtrl = TextEditingController(
      text: d.usualCycleLength?.toString() ?? '',
    );
    _periodDurationCtrl = TextEditingController(
      text: d.lastPeriodDuration?.toString() ?? '',
    );

    _selectedAvatar = d.avatarUrl.trim().isNotEmpty
        ? d.avatarUrl.trim()
        : kDefaultAvatarAsset;
    _pcosStatus = d.pcosStatus;
    _isCycleRegular = d.isCycleRegular;
    _lastPeriodStart = d.lastPeriodStart;

    for (final c in [
      _nameCtrl,
      _phoneCtrl,
      _ageCtrl,
      _cycleLengthCtrl,
      _periodDurationCtrl,
    ]) {
      c.addListener(_onFieldChanged);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _ageCtrl.dispose();
    _cycleLengthCtrl.dispose();
    _periodDurationCtrl.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (!mounted) return;
    setState(() {
      if (_saveError != null) _saveError = null;
    });
  }

  /// Normalizes phone input by stripping spaces, dashes, and optional `+91`.
  static String normalizePhone(String raw) {
    var cleaned = raw.replaceAll(RegExp(r'[\s\-()]'), '');
    if (cleaned.startsWith('+91')) {
      cleaned = cleaned.substring(3);
    } else if (cleaned.startsWith('91') && cleaned.length == 12) {
      cleaned = cleaned.substring(2);
    }
    return cleaned;
  }

  String? get _nameError {
    final v = _nameCtrl.text.trim();
    if (v.isEmpty) return 'Name is required.';
    if (v.length < 2 || v.length > 50) {
      return 'Name must be between 2 and 50 characters.';
    }
    return null;
  }

  String? get _phoneError {
    final raw = _phoneCtrl.text.trim();
    if (raw.isEmpty) return null;
    final digits = normalizePhone(raw);
    if (!RegExp(r'^\d{10}$').hasMatch(digits)) {
      return 'Enter a valid 10-digit phone number.';
    }
    return null;
  }

  String? get _ageError {
    final raw = _ageCtrl.text.trim();
    if (raw.isEmpty) return null;
    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 10 || parsed > 99) {
      return 'Age must be between 10 and 99.';
    }
    return null;
  }

  String? get _cycleLengthError {
    final raw = _cycleLengthCtrl.text.trim();
    if (raw.isEmpty) return null;
    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 15 || parsed > 60) {
      return 'Cycle length must be between 15 and 60 days.';
    }
    return null;
  }

  String? get _periodDurationError {
    final raw = _periodDurationCtrl.text.trim();
    if (raw.isEmpty) return null;
    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 1 || parsed > 15) {
      return 'Period duration must be between 1 and 15 days.';
    }
    return null;
  }

  String? get _lastPeriodError {
    final d = _lastPeriodStart;
    if (d == null) return null;
    final today = DateTime.now();
    final endOfToday = DateTime(today.year, today.month, today.day, 23, 59, 59);
    if (d.isAfter(endOfToday)) {
      return 'Last period start cannot be in the future.';
    }
    return null;
  }

  bool get _isValid =>
      _nameError == null &&
      _phoneError == null &&
      _ageError == null &&
      _cycleLengthError == null &&
      _periodDurationError == null &&
      _lastPeriodError == null;

  bool get _hasChanges => _buildChangedFields().isNotEmpty;

  Map<String, dynamic> _buildChangedFields() {
    final d = widget.initialData;
    final changed = <String, dynamic>{};

    final initialNameClean =
        (d.name == 'SYNCO User' || d.name == 'User') ? '' : d.name.trim();
    final newName = _nameCtrl.text.trim();
    if (newName != initialNameClean && newName.isNotEmpty) {
      changed['name'] = newName;
      if (d.hasLegacyUsernameKey) {
        changed['username'] = newName;
      }
    }

    final initialPhoneClean = normalizePhone(d.phone);
    final newPhoneRaw = _phoneCtrl.text.trim();
    final newPhoneClean =
        newPhoneRaw.isEmpty ? '' : normalizePhone(newPhoneRaw);
    if (newPhoneClean != initialPhoneClean) {
      changed['phone'] = newPhoneClean.isEmpty ? null : newPhoneClean;
    }

    final newAge = int.tryParse(_ageCtrl.text.trim());
    if (newAge != d.age) {
      changed['age'] = newAge;
    }

    final initialAvatar =
        d.avatarUrl.trim().isNotEmpty ? d.avatarUrl.trim() : kDefaultAvatarAsset;
    if (_selectedAvatar != initialAvatar) {
      changed['avatar_url'] = _selectedAvatar;
    }

    if (_pcosStatus != d.pcosStatus) {
      changed['diagnosis_status'] = _pcosStatus.toDbValue();
    }

    final newCycleLen = int.tryParse(_cycleLengthCtrl.text.trim());
    if (newCycleLen != d.usualCycleLength) {
      changed['usual_cycle_length'] = newCycleLen;
      changed['average_cycle_length_days'] = newCycleLen;
    }

    if (_isCycleRegular != d.isCycleRegular && _isCycleRegular != null) {
      changed['is_cycle_regular'] = _isCycleRegular;
      changed['period_regularity'] =
          _isCycleRegular! ? 'Regular' : 'Irregular';
    }

    if (!_sameDate(d.lastPeriodStart, _lastPeriodStart) &&
        _lastPeriodStart != null) {
      changed['last_period_start'] = _lastPeriodStart!.toIso8601String();
    }

    final newDuration = int.tryParse(_periodDurationCtrl.text.trim());
    if (newDuration != d.lastPeriodDuration) {
      changed['last_period_duration_days'] = newDuration;
    }

    return changed;
  }

  static bool _sameDate(DateTime? a, DateTime? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  Future<void> _pickLastPeriodDate() async {
    final now = DateTime.now();
    final initial = _lastPeriodStart != null && !_lastPeriodStart!.isAfter(now)
        ? _lastPeriodStart!
        : now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year, now.month, now.day),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.accentPink,
              onPrimary: AppColors.pureWhite,
              surface: AppColors.creamWhite,
              onSurface: AppColors.textDark,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        _lastPeriodStart = picked;
        _saveError = null;
      });
    }
  }

  Future<bool> _handleBackPressed() async {
    if (!_hasChanges || _isSaving) {
      return true;
    }

    final discard = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.creamWhite,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(
          24,
          14,
          24,
          24 + MediaQuery.paddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            const SizedBox(height: 18),
            Text(
              'Discard unsaved changes?',
              style: GoogleFonts.playfairDisplay(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You have edited your profile details. Going back now will discard those changes.',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: AppColors.textMedium,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.darkGreen,
                        side: BorderSide(
                          color: AppColors.darkGreen.withValues(alpha: 0.4),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: Text(
                        'Keep editing',
                        style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentCoral,
                        foregroundColor: AppColors.pureWhite,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: Text(
                        'Discard',
                        style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return discard == true;
  }

  Future<void> _saveChanges() async {
    if (!_isValid || !_hasChanges || _isSaving) return;

    final changedFields = _buildChangedFields();
    if (changedFields.isEmpty) return;

    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    final currentProfile = ref.read(authNotifierProvider).userProfile ??
        UserProfile(
          id: widget.initialData.uid,
          username: widget.initialData.name,
          avatarUrl: widget.initialData.avatarUrl,
          email: widget.initialData.email,
        );

    final updatedLocalProfile = currentProfile.copyWith(
      username: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim().isEmpty
          ? null
          : normalizePhone(_phoneCtrl.text.trim()),
      age: int.tryParse(_ageCtrl.text.trim()) ?? currentProfile.age,
      avatarUrl: _selectedAvatar,
      diagnosisStatus: _pcosStatus,
      averageCycleLengthDays: int.tryParse(_cycleLengthCtrl.text.trim()),
      periodRegularity: _isCycleRegular == null
          ? currentProfile.periodRegularity
          : (_isCycleRegular! ? 'Regular' : 'Irregular'),
    );

    try {
      if (widget.onSaveOverride != null) {
        await widget.onSaveOverride!(changedFields, updatedLocalProfile);
      } else {
        await ref
            .read(authNotifierProvider.notifier)
            .patchProfileFields(changedFields, updatedLocalProfile);
        ref.invalidate(cycleProvider);
        ref.invalidate(periodLogsProvider);
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final canSave = _isValid && _hasChanges && !_isSaving;

    return PopScope(
      canPop: !_hasChanges && !_isSaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _handleBackPressed();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop(false);
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(
          backgroundColor: AppColors.creamWhite,
          body: SyncoFloralBackground(
            customFlowers: const [
              SyncoFlowerPlacement(
                assetPath: 'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
                top: -18,
                right: -28,
                size: 112,
                opacity: 0.20,
              ),
              SyncoFlowerPlacement(
                assetPath:
                    'assets/flowers/Crayon-Style Peach Blossom Sticker.png',
                bottom: 84,
                left: -34,
                size: 120,
                opacity: 0.18,
              ),
            ],
            child: SafeArea(
              child: Column(
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      children: [
                        SyncoBackButton(
                          onTap: () async {
                            final shouldPop = await _handleBackPressed();
                            if (shouldPop && context.mounted) {
                              Navigator.of(context).pop(false);
                            }
                          },
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Edit Profile',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.playfairDisplay(
                              fontWeight: FontWeight.w700,
                              fontSize: 23,
                              color: AppColors.darkGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Form body
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        24 + bottomInset,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_saveError != null) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.accentCoral
                                    .withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: AppColors.accentCoral
                                      .withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: AppColors.accentCoral,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _saveError!,
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        color: AppColors.textDark,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Avatar Picker Card
                          ProfileSectionCard(
                            title: 'Choose Avatar',
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: kSyncoAvatarAssets.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 4,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                              ),
                              itemBuilder: (context, index) {
                                final item = kSyncoAvatarAssets[index];
                                final isSelected =
                                    _selectedAvatar == item.assetPath;
                                return Semantics(
                                  button: true,
                                  selected: isSelected,
                                  label: 'Select ${item.label} avatar',
                                  child: InkWell(
                                    onTap: () => setState(() {
                                      _selectedAvatar = item.assetPath;
                                      _saveError = null;
                                    }),
                                    borderRadius: BorderRadius.circular(999),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isSelected
                                            ? AppColors.babyPink
                                                .withValues(alpha: 0.7)
                                            : AppColors.creamWhite
                                                .withValues(alpha: 0.6),
                                        border: Border.all(
                                          color: isSelected
                                              ? AppColors.accentPink
                                              : AppColors.borderGrey
                                                  .withValues(alpha: 0.5),
                                          width: isSelected ? 2.2 : 1,
                                        ),
                                      ),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          ClipOval(
                                            child: ProfileAvatarView(
                                              avatarUrl: item.assetPath,
                                              size: 56,
                                            ),
                                          ),
                                          if (isSelected)
                                            Positioned(
                                              right: 0,
                                              bottom: 0,
                                              child: Container(
                                                width: 18,
                                                height: 18,
                                                decoration: const BoxDecoration(
                                                  color: AppColors.accentPink,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.check_rounded,
                                                  size: 12,
                                                  color: AppColors.pureWhite,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Personal Details Card
                          ProfileSectionCard(
                            title: 'Account Details',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildTextField(
                                  label: 'Full Name *',
                                  controller: _nameCtrl,
                                  hint: 'Enter your name',
                                  icon: Icons.person_outline_rounded,
                                  keyboardType: TextInputType.name,
                                  textInputAction: TextInputAction.next,
                                  errorText: _nameError,
                                ),
                                const SizedBox(height: 16),
                                _buildReadOnlyEmail(),
                                const SizedBox(height: 16),
                                _buildTextField(
                                  label: 'Phone Number',
                                  controller: _phoneCtrl,
                                  hint: '10-digit mobile number',
                                  icon: Icons.phone_outlined,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  errorText: _phoneError,
                                ),
                                const SizedBox(height: 16),
                                _buildTextField(
                                  label: 'Age',
                                  controller: _ageCtrl,
                                  hint: 'e.g. 24',
                                  icon: Icons.cake_outlined,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  errorText: _ageError,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Health & Cycle Card
                          ProfileSectionCard(
                            title: 'Health & Cycle',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'PCOS Status',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: PcosDiagnosisStatus.values
                                      .map((status) {
                                    final selected = _pcosStatus == status;
                                    final label =
                                        humanizePcosStatus(status.toDbValue());
                                    return ChoiceChip(
                                      label: Text(label),
                                      selected: selected,
                                      onSelected: (_) => setState(() {
                                        _pcosStatus = status;
                                        _saveError = null;
                                      }),
                                      selectedColor: AppColors.babyPink,
                                      backgroundColor: AppColors.creamWhite
                                          .withValues(alpha: 0.7),
                                      labelStyle: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: selected
                                            ? AppColors.darkGreen
                                            : AppColors.textDark,
                                      ),
                                      side: BorderSide(
                                        color: selected
                                            ? AppColors.accentPink
                                            : AppColors.borderGrey,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 16),
                                _buildTextField(
                                  label: 'Usual Cycle Length (days)',
                                  controller: _cycleLengthCtrl,
                                  hint: '15 – 60 days',
                                  icon: Icons.loop_rounded,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.next,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  errorText: _cycleLengthError,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Cycle Regularity',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _RegularityOption(
                                        label: 'Regular',
                                        selected: _isCycleRegular == true,
                                        onTap: () => setState(() {
                                          _isCycleRegular = true;
                                          _saveError = null;
                                        }),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _RegularityOption(
                                        label: 'Irregular',
                                        selected: _isCycleRegular == false,
                                        onTap: () => setState(() {
                                          _isCycleRegular = false;
                                          _saveError = null;
                                        }),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Last Period Start',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Semantics(
                                  button: true,
                                  label: 'Select last period start date',
                                  child: InkWell(
                                    onTap: _pickLastPeriodDate,
                                    borderRadius: BorderRadius.circular(16),
                                    child: Container(
                                      constraints:
                                          const BoxConstraints(minHeight: 50),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.creamWhite
                                            .withValues(alpha: 0.6),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: _lastPeriodError != null
                                              ? AppColors.accentCoral
                                              : AppColors.borderGrey,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.calendar_today_outlined,
                                            size: 18,
                                            color: AppColors.accentOrange,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              _lastPeriodStart != null
                                                  ? formatProfileDate(
                                                      _lastPeriodStart,
                                                    )
                                                  : 'Select date',
                                              style: GoogleFonts.inter(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                                color: _lastPeriodStart != null
                                                    ? AppColors.textDark
                                                    : AppColors.textMedium,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            Icons.edit_calendar_rounded,
                                            size: 18,
                                            color: AppColors.darkGreen,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                if (_lastPeriodError != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    _lastPeriodError!,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: AppColors.accentCoral,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),
                                _buildTextField(
                                  label: 'Last Period Duration (days)',
                                  controller: _periodDurationCtrl,
                                  hint: '1 – 15 days',
                                  icon: Icons.timelapse_rounded,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.done,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  errorText: _periodDurationError,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Sticky bottom Save bar
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    decoration: BoxDecoration(
                      color: AppColors.creamWhite.withValues(alpha: 0.96),
                      border: Border(
                        top: BorderSide(
                          color: AppColors.borderGrey.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: canSave ? _saveChanges : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accentPink,
                          disabledBackgroundColor:
                              AppColors.accentPink.withValues(alpha: 0.35),
                          foregroundColor: AppColors.pureWhite,
                          disabledForegroundColor:
                              AppColors.pureWhite.withValues(alpha: 0.8),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: AppColors.pureWhite,
                                ),
                              )
                            : Text(
                                'Save changes',
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReadOnlyEmail() {
    final emailText = widget.initialData.email.trim().isNotEmpty
        ? widget.initialData.email.trim()
        : 'Not set';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Email',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: AppColors.creamWhite.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.borderGrey.withValues(alpha: 0.5),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.mail_outline_rounded,
                size: 18,
                color: AppColors.textMedium,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  emailText,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textMedium,
                  ),
                ),
              ),
              const Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: AppColors.textMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'To change your email, contact support.',
          style: GoogleFonts.inter(
            fontSize: 11.5,
            color: AppColors.textMedium,
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required TextInputType keyboardType,
    required TextInputAction textInputAction,
    List<TextInputFormatter>? inputFormatters,
    String? errorText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          inputFormatters: inputFormatters,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textDark,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.inter(
              fontSize: 13.5,
              color: AppColors.textMedium.withValues(alpha: 0.7),
            ),
            prefixIcon: Icon(icon, size: 18, color: AppColors.darkGreen),
            errorText: errorText,
            errorMaxLines: 2,
            filled: true,
            fillColor: AppColors.creamWhite.withValues(alpha: 0.6),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.borderGrey),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.borderGrey),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide:
                  const BorderSide(color: AppColors.accentPink, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.accentCoral),
            ),
          ),
        ),
      ],
    );
  }
}

class _RegularityOption extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RegularityOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label cycle regularity',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.babyPink.withValues(alpha: 0.8)
                : AppColors.creamWhite.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.accentPink : AppColors.borderGrey,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.darkGreen : AppColors.textDark,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
