import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/backend.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../../models/user_profile.dart';
import '../auth/providers/auth_provider.dart';
import 'edit_profile_screen.dart';
import 'widgets/profile_shared_widgets.dart';

class UserProfileScreen extends ConsumerStatefulWidget {
  /// Optional initial Firestore-style map for deterministic widget tests.
  final Map<String, dynamic>? initialFirestoreData;

  /// Optional initial error message for deterministic widget tests.
  final String? initialErrorMessage;

  /// Skips the initial Firestore fetch when true (used in tests).
  final bool skipInitialFetch;

  const UserProfileScreen({
    super.key,
    this.initialFirestoreData,
    this.initialErrorMessage,
    this.skipInitialFetch = false,
  });

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen> {
  bool _isLoading = true;
  bool _isDeleting = false;
  String? _errorMessage;
  Map<String, dynamic>? _firestoreData;

  @override
  void initState() {
    super.initState();
    if (widget.skipInitialFetch) {
      _isLoading = false;
      _firestoreData = widget.initialFirestoreData;
      _errorMessage = widget.initialErrorMessage;
    } else {
      _loadProfile();
    }
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final fbUser = Backend.auth?.currentUser;
      final db = Backend.firestore;
      if (fbUser == null || db == null) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _firestoreData = widget.initialFirestoreData;
        });
        return;
      }

      final doc = await db.collection('users').doc(fbUser.uid).get();
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _firestoreData = doc.data();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Could not load your profile. Please try again.';
      });
    }
  }

  int? _parseInt(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString().trim());
  }

  bool? _parseBool(dynamic raw) {
    if (raw is bool) return raw;
    if (raw is String) {
      final lower = raw.trim().toLowerCase();
      if (lower == 'true' || lower == 'regular') return true;
      if (lower == 'false' || lower == 'irregular') return false;
    }
    return null;
  }

  DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text);
  }

  String? _firstNonEmpty(List<String?> values) {
    for (final v in values) {
      if (v != null && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }

  String? _humanizeLabel(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();
    final pcos = humanizePcosStatus(trimmed);
    if (pcos.isNotEmpty) return pcos;
    final spaced = trimmed
        .replaceAll('_', ' ')
        .replaceAllMapped(
          RegExp(r'([a-z])([A-Z])'),
          (m) => '${m.group(1)} ${m.group(2)}',
        )
        .trim();
    if (spaced.isEmpty) return null;
    return spaced[0].toUpperCase() + spaced.substring(1).toLowerCase();
  }

  Future<void> _openEditProfile(EditableProfileData initialData) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EditProfileScreen(initialData: initialData),
      ),
    );
    if (saved == true && mounted) {
      await _loadProfile();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Profile updated',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppColors.darkGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final fbUser = Backend.auth?.currentUser;
    final authState = ref.watch(authNotifierProvider);
    final profile = authState.userProfile;

    final avatarUrl = _firstNonEmpty([
          _firestoreData?['avatar_url']?.toString(),
          profile?.avatarUrl,
          fbUser?.photoURL,
        ]) ??
        '';

    final name = _firstNonEmpty([
      _firestoreData?['name']?.toString(),
      _firestoreData?['username']?.toString(),
      profile?.username,
      fbUser?.displayName,
    ]);

    final email = _firstNonEmpty([
      fbUser?.email,
      _firestoreData?['email']?.toString(),
      profile?.email,
    ]);

    final phone = _firstNonEmpty([
      _firestoreData?['phone']?.toString(),
      profile?.phone,
      fbUser?.phoneNumber,
    ]);

    final ageInt = _parseInt(_firestoreData?['age']) ??
        (profile != null &&
                (_firestoreData == null || _firestoreData!.containsKey('age'))
            ? profile.age
            : null);

    final rawDiagnosis = _firstNonEmpty([
      _firestoreData?['diagnosis_status']?.toString(),
      profile?.diagnosisStatus.toDbValue(),
    ]);
    final diagnosis = _humanizeLabel(rawDiagnosis);

    final primaryGoal = _humanizeLabel(
      _firestoreData?['primary_goal']?.toString() ?? profile?.primaryGoal,
    );

    final cycleLenInt = _parseInt(_firestoreData?['usual_cycle_length']) ??
        _parseInt(_firestoreData?['average_cycle_length_days']) ??
        profile?.averageCycleLengthDays;

    final isRegular = _parseBool(_firestoreData?['is_cycle_regular']) ??
        _parseBool(_firestoreData?['period_regularity']) ??
        _parseBool(profile?.periodRegularity);

    final lastPeriodDate = _parseDate(_firestoreData?['last_period_start']);
    final lastDurationInt =
        _parseInt(_firestoreData?['last_period_duration_days']);

    final heightCm = _firestoreData?['height_cm']?.toString();
    final weightKg = _firestoreData?['weight_kg']?.toString();

    final completeness = ProfileCompletenessResult.compute(
      name: name,
      phone: phone,
      age: ageInt,
      pcosStatus: rawDiagnosis,
      cycleLength: cycleLenInt,
      isCycleRegular: isRegular,
      lastPeriodStart: lastPeriodDate,
      lastPeriodDuration: lastDurationInt,
    );

    final editData = EditableProfileData(
      uid: fbUser?.uid ?? profile?.id ?? '',
      name: name ?? '',
      email: email ?? '',
      phone: phone ?? '',
      age: ageInt,
      avatarUrl: avatarUrl,
      pcosStatus: PcosDiagnosisStatusExtension.fromDbValue(rawDiagnosis),
      usualCycleLength: cycleLenInt,
      isCycleRegular: isRegular,
      lastPeriodStart: lastPeriodDate,
      lastPeriodDuration: lastDurationInt,
      hasLegacyUsernameKey: _firestoreData?.containsKey('username') ?? false,
    );

    final showEmailInHero = email != null && email.isNotEmpty;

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
              bottom: -24,
              right: -28,
              size: 132,
              opacity: 0.16,
            ),
            SyncoFlowerPlacement(
              assetPath:
                  'assets/flowers/Crayon-Style Peach Blossom Sticker.png',
              bottom: 180,
              left: -38,
              size: 120,
              opacity: 0.14,
            ),
          ],
          child: SafeArea(
            child: Column(
              children: [
                // App Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
                  child: Row(
                    children: [
                      const SyncoBackButton(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'My Profile',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.playfairDisplay(
                            fontWeight: FontWeight.w700,
                            fontSize: 24,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                      if (!_isLoading && _errorMessage == null)
                        Semantics(
                          button: true,
                          label: 'Edit profile',
                          child: TextButton(
                            onPressed: () => _openEditProfile(editData),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              foregroundColor: AppColors.accentPink,
                            ),
                            child: Text(
                              'Edit',
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Body
                Expanded(
                  child: _isLoading
                      ? const ProfileSkeletonLoader()
                      : _errorMessage != null
                          ? SyncoStateView(
                              icon: Icons.error_outline_rounded,
                              title: 'Could not load profile',
                              subtitle: _errorMessage!,
                              actionLabel: 'Retry',
                              onAction: _loadProfile,
                            )
                          : RefreshIndicator(
                              color: AppColors.accentPink,
                              onRefresh: _loadProfile,
                              child: SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(
                                  parent: BouncingScrollPhysics(),
                                ),
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  32,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    // 1. Hero Card
                                    StaggeredProfileEntrance(
                                      index: 0,
                                      child: _buildHeroCard(
                                        name: name ?? 'Your Profile',
                                        email: email,
                                        avatarUrl: avatarUrl,
                                        diagnosis: diagnosis,
                                        regularity: isRegular == null
                                            ? null
                                            : (isRegular
                                                ? 'Regular cycle'
                                                : 'Irregular cycle'),
                                        onEditTap: () =>
                                            _openEditProfile(editData),
                                      ),
                                    ),
                                    const SizedBox(height: 16),

                                    // 2. Profile Completeness Bar (hidden at 100%)
                                    if (!completeness.isComplete) ...[
                                      StaggeredProfileEntrance(
                                        index: 1,
                                        child: _buildCompletenessCard(
                                          completeness,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                    ],

                                    // 3. 3-Stat Row
                                    StaggeredProfileEntrance(
                                      index: 2,
                                      child: _buildStatsRow(
                                        ageText:
                                            ageInt != null ? '$ageInt' : '--',
                                        cycleText: cycleLenInt != null
                                            ? '$cycleLenInt d'
                                            : '--',
                                        lastPeriodText: formatProfileDate(
                                          lastPeriodDate,
                                          short: true,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),

                                    // 4. Account Card
                                    StaggeredProfileEntrance(
                                      index: 3,
                                      child: ProfileSectionCard(
                                        title: 'Account',
                                        child: _buildDividedRows([
                                          ProfileDetailRow(
                                            icon: Icons.person_outline_rounded,
                                            label: 'Name',
                                            value: name ?? 'Not set',
                                            circleBg: AppColors.babyPink,
                                            iconColor: AppColors.accentPink,
                                          ),
                                          if (!showEmailInHero)
                                            ProfileDetailRow(
                                              icon: Icons.mail_outline_rounded,
                                              label: 'Email',
                                              value: email ?? 'Not set',
                                              circleBg: AppColors.paleGreenCard,
                                              iconColor: AppColors.darkGreen,
                                            ),
                                          ProfileDetailRow(
                                            icon: Icons.phone_outlined,
                                            label: 'Phone',
                                            value: phone ?? 'Not set',
                                            circleBg: const Color(0xFFFFF1E4),
                                            iconColor: AppColors.accentOrange,
                                          ),
                                          ProfileDetailRow(
                                            icon: Icons.cake_outlined,
                                            label: 'Age',
                                            value: ageInt != null
                                                ? '$ageInt years'
                                                : 'Not set',
                                            circleBg: AppColors.paleGreenCard,
                                            iconColor: AppColors.accentOlive,
                                          ),
                                        ]),
                                      ),
                                    ),
                                    const SizedBox(height: 16),

                                    // 5. Health & Cycle Card
                                    StaggeredProfileEntrance(
                                      index: 4,
                                      child: ProfileSectionCard(
                                        title: 'Health & cycle',
                                        child: _buildDividedRows([
                                          ProfileDetailRow(
                                            icon: Icons
                                                .medical_information_outlined,
                                            label: 'PCOS status',
                                            value: diagnosis ?? 'Not set',
                                            circleBg: AppColors.babyPink,
                                            iconColor: AppColors.accentPink,
                                          ),
                                          ProfileDetailRow(
                                            icon: Icons.loop_rounded,
                                            label: 'Usual cycle length',
                                            value: cycleLenInt != null
                                                ? '$cycleLenInt days'
                                                : 'Not set',
                                            circleBg: AppColors.paleGreenCard,
                                            iconColor: AppColors.darkGreen,
                                          ),
                                          ProfileDetailRow(
                                            icon: Icons.event_repeat_rounded,
                                            label: 'Cycle regularity',
                                            value: isRegular == null
                                                ? 'Not set'
                                                : (isRegular
                                                    ? 'Regular'
                                                    : 'Irregular'),
                                            circleBg: const Color(0xFFFFF1E4),
                                            iconColor: AppColors.accentOrange,
                                          ),
                                          ProfileDetailRow(
                                            icon: Icons.calendar_today_outlined,
                                            label: 'Last period start',
                                            value: lastPeriodDate != null
                                                ? formatProfileDate(
                                                    lastPeriodDate,
                                                  )
                                                : 'Not set',
                                            circleBg: AppColors.accentCoral
                                                .withValues(alpha: 0.12),
                                            iconColor: AppColors.accentCoral,
                                          ),
                                          ProfileDetailRow(
                                            icon: Icons.timelapse_rounded,
                                            label: 'Last period duration',
                                            value: lastDurationInt != null
                                                ? '$lastDurationInt days'
                                                : 'Not set',
                                            circleBg: AppColors.paleGreenCard,
                                            iconColor: AppColors.accentOlive,
                                          ),
                                          if (heightCm != null)
                                            ProfileDetailRow(
                                              icon: Icons.height_rounded,
                                              label: 'Height',
                                              value: '$heightCm cm',
                                              circleBg: AppColors.paleGreenCard,
                                              iconColor: AppColors.darkGreen,
                                            ),
                                          if (weightKg != null)
                                            ProfileDetailRow(
                                              icon:
                                                  Icons.monitor_weight_outlined,
                                              label: 'Weight',
                                              value: '$weightKg kg',
                                              circleBg: const Color(0xFFFFF1E4),
                                              iconColor: AppColors.accentOrange,
                                            ),
                                          if (primaryGoal != null)
                                            ProfileDetailRow(
                                              icon: Icons.flag_outlined,
                                              label: 'Goal',
                                              value: primaryGoal,
                                              circleBg: AppColors.babyPink,
                                              iconColor: AppColors.accentPink,
                                            ),
                                        ]),
                                      ),
                                    ),
                                    const SizedBox(height: 20),

                                    // 6. Primary Edit Profile & Sign Out Actions
                                    StaggeredProfileEntrance(
                                      index: 5,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          SizedBox(
                                            height: 52,
                                            child: ElevatedButton.icon(
                                              onPressed: () =>
                                                  _openEditProfile(editData),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    AppColors.accentPink,
                                                foregroundColor:
                                                    AppColors.pureWhite,
                                                elevation: 0,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                                size: 18,
                                              ),
                                              label: Text(
                                                'Edit profile',
                                                style: GoogleFonts.inter(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          SizedBox(
                                            height: 52,
                                            child: OutlinedButton.icon(
                                              onPressed: () async {
                                                Navigator.of(context).pop();
                                                await ref
                                                    .read(
                                                      authNotifierProvider
                                                          .notifier,
                                                    )
                                                    .logout();
                                              },
                                              style: OutlinedButton.styleFrom(
                                                backgroundColor: AppColors
                                                    .pureWhite
                                                    .withValues(alpha: 0.78),
                                                foregroundColor:
                                                    AppColors.darkGreen,
                                                side: BorderSide(
                                                  color: AppColors.darkGreen
                                                      .withValues(alpha: 0.45),
                                                  width: 1.2,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.logout_rounded,
                                                size: 18,
                                              ),
                                              label: Text(
                                                'Sign out',
                                                style: GoogleFonts.inter(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 28),
                                          Divider(
                                            color: AppColors.borderGrey
                                                .withValues(alpha: 0.6),
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            'Account',
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.inter(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textMedium,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Center(
                                            child: TextButton(
                                              onPressed: _isDeleting
                                                  ? null
                                                  : _confirmDeleteAccount,
                                              style: TextButton.styleFrom(
                                                minimumSize:
                                                    const Size(48, 48),
                                                foregroundColor:
                                                    AppColors.accentCoral,
                                              ),
                                              child: _isDeleting
                                                  ? const SizedBox(
                                                      width: 18,
                                                      height: 18,
                                                      child:
                                                          CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: AppColors
                                                            .accentCoral,
                                                      ),
                                                    )
                                                  : Text(
                                                      'Delete my account',
                                                      style: GoogleFonts.inter(
                                                        fontSize: 13.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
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

  Widget _buildHeroCard({
    required String name,
    required String? email,
    required String avatarUrl,
    required String? diagnosis,
    required String? regularity,
    required VoidCallback onEditTap,
  }) {
    final chips = <({String label, Color bg, Color fg})>[
      if (diagnosis != null && diagnosis.isNotEmpty)
        (
          label: 'PCOS: $diagnosis',
          bg: AppColors.pureWhite.withValues(alpha: 0.85),
          fg: AppColors.darkGreen,
        ),
      if (regularity != null && regularity.isNotEmpty)
        (
          label: regularity,
          bg: AppColors.paleGreenCard,
          fg: AppColors.darkGreen,
        ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AppColors.babyPink,
            Color(0xFFFFE5D9),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.accentPink.withValues(alpha: 0.25),
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Semantics(
            button: true,
            label: 'Change profile avatar',
            child: GestureDetector(
              onTap: onEditTap,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.accentPink.withValues(alpha: 0.55),
                        width: 2,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: AppColors.pureWhite,
                        shape: BoxShape.circle,
                      ),
                      child: ClipOval(
                        child: Container(
                          width: 84,
                          height: 84,
                          color: AppColors.creamWhite,
                          child: ProfileAvatarView(
                            avatarUrl: avatarUrl,
                            size: 84,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: AppColors.accentPink,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.pureWhite,
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.edit_rounded,
                        size: 14,
                        color: AppColors.pureWhite,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            name,
            textAlign: TextAlign.center,
            style: GoogleFonts.playfairDisplay(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          if (email != null && email.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              email,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: AppColors.textMedium,
              ),
            ),
          ],
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: chips
                  .map(
                    (c) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        c.label,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.fg,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompletenessCard(ProfileCompletenessResult result) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.borderGrey.withValues(alpha: 0.55),
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Profile ${result.percent}% complete',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
              Text(
                '${result.percent}%',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accentPink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (result.percent / 100).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: AppColors.babyPink.withValues(alpha: 0.45),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.accentPink),
            ),
          ),
          if (result.hintText.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              result.hintText,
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

  Widget _buildStatsRow({
    required String ageText,
    required String cycleText,
    required String lastPeriodText,
  }) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            label: 'Age',
            value: ageText,
            bg: AppColors.paleGreenCard,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            label: 'Cycle length',
            value: cycleText,
            bg: AppColors.babyPink.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            label: 'Last period',
            value: lastPeriodText,
            bg: const Color(0xFFFFF1E4),
          ),
        ),
      ],
    );
  }

  Widget _buildDividedRows(List<Widget> rows) {
    return Column(
      children: [
        for (int i = 0; i < rows.length; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(
                height: 1,
                color: AppColors.borderGrey.withValues(alpha: 0.55),
              ),
            ),
          rows[i],
        ],
      ],
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showModalBottomSheet<bool>(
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
              'Delete your account?',
              style: GoogleFonts.playfairDisplay(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: AppColors.accentCoral,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This will permanently remove your profile, cycle logs, and saved reports. This action cannot be undone.',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: AppColors.textDark,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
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
                  'Yes, delete my account',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  'Cancel',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await ref.read(authNotifierProvider.notifier).deleteAccount();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      final message = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.accentCoral,
        ),
      );
    }
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color bg;

  const _StatTile({
    required this.label,
    required this.value,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.borderGrey.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textMedium,
            ),
          ),
        ],
      ),
    );
  }
}
