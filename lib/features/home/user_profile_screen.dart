import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/backend.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../auth/providers/auth_provider.dart';

class UserProfileScreen extends ConsumerStatefulWidget {
  const UserProfileScreen({super.key});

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
    _loadProfile();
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
          _firestoreData = null;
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
        _errorMessage = 'Could not load your profile from Firebase.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final fbUser = Backend.auth?.currentUser;
    final authState = ref.watch(authNotifierProvider);
    final profile = authState.userProfile;

    final photoUrl = (fbUser?.photoURL?.trim().isNotEmpty == true)
        ? fbUser!.photoURL!.trim()
        : (profile?.avatarUrl.trim().isNotEmpty == true
            ? profile!.avatarUrl.trim()
            : '');

    final name = _firstNonEmpty([
      _firestoreData?['username']?.toString(),
      _firestoreData?['name']?.toString(),
      fbUser?.displayName,
      profile?.username,
    ]);

    final email = _firstNonEmpty([
      fbUser?.email,
      _firestoreData?['email']?.toString(),
      profile?.email,
    ]);

    final phone = _firstNonEmpty([
      fbUser?.phoneNumber,
      _firestoreData?['phone']?.toString(),
      profile?.phone,
    ]);

    final age = _firestoreData?['age']?.toString() ??
        _firestoreData?['age_range']?.toString() ??
        (profile != null ? '${profile.age}' : null);

    final heightCm = _firestoreData?['height_cm']?.toString();
    final weightKg = _firestoreData?['weight_kg']?.toString();
    final diagnosis = _humanizeLabel(
      _firestoreData?['diagnosis_status']?.toString(),
    );
    final primaryGoal = _humanizeLabel(
      _firestoreData?['primary_goal']?.toString(),
    );
    final cycleLen = _firestoreData?['usual_cycle_length']?.toString();
    final isRegular = _firestoreData?['is_cycle_regular'];
    final lastPeriodRaw = _firestoreData?['last_period_start']?.toString();
    final lastPeriodFormatted = _formatDate(lastPeriodRaw);
    final lastDuration =
        _firestoreData?['last_period_duration_days']?.toString();

    final hasAnyDetails = [
      name,
      email,
      phone,
      age,
      heightCm,
      weightKg,
      diagnosis,
      primaryGoal,
      cycleLen,
      lastPeriodFormatted,
    ].any((e) => e != null && e.trim().isNotEmpty);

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
              top: 52,
              right: -24,
              size: 80,
              opacity: 0.55,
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
                      const SyncoBackButton(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'My Profile',
                          style: GoogleFonts.playfairDisplay(
                            fontWeight: FontWeight.w700,
                            fontSize: 24,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Body
                Expanded(
                  child: _isLoading
                      ? const SyncoStateView(
                          isLoading: true,
                          title: 'Loading profile',
                          subtitle: 'Fetching your account details...',
                        )
                      : _errorMessage != null
                          ? SyncoStateView(
                              icon: Icons.error_outline_rounded,
                              title: 'Could not load profile',
                              subtitle: _errorMessage!,
                              actionLabel: 'Retry',
                              onAction: _loadProfile,
                            )
                          : !hasAnyDetails
                              ? SyncoStateView(
                                  icon: Icons.person_outline_rounded,
                                  title: 'No profile details yet',
                                  subtitle:
                                      'Complete onboarding or log your cycle to see your personal details here.',
                                  actionLabel: 'Refresh',
                                  onAction: _loadProfile,
                                )
                              : RefreshIndicator(
                                  color: AppColors.accentPink,
                                  onRefresh: _loadProfile,
                                  child: SingleChildScrollView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(
                                      parent: BouncingScrollPhysics(),
                                    ),
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      8,
                                      16,
                                      28,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        // Profile Overview Card
                                        Container(
                                          padding: const EdgeInsets.all(22),
                                          decoration: BoxDecoration(
                                            color: AppColors.pureWhite
                                                .withValues(alpha: 0.96),
                                            borderRadius:
                                                BorderRadius.circular(26),
                                            border: Border.all(
                                              color: AppColors.borderGrey,
                                            ),
                                            boxShadow: const [
                                              BoxShadow(
                                                color: AppColors.shadowColor,
                                                blurRadius: 16,
                                                offset: Offset(0, 6),
                                              ),
                                            ],
                                          ),
                                          child: Stack(
                                            children: [
                                              Positioned(
                                                top: 0,
                                                right: 0,
                                                child: IgnorePointer(
                                                  child: Opacity(
                                                    opacity: 0.85,
                                                    child: Image.asset(
                                                      'assets/flowers/Crayon-Textured Yellow Flower Sticker.png',
                                                      width: 28,
                                                      height: 28,
                                                      fit: BoxFit.contain,
                                                      errorBuilder: (_, _, _) =>
                                                          const SizedBox
                                                              .shrink(),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: double.infinity,
                                                child: Column(
                                                  children: [
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.all(
                                                        4,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color:
                                                            AppColors.babyPink,
                                                        shape: BoxShape.circle,
                                                        border: Border.all(
                                                          color: AppColors
                                                              .blushPinkLight,
                                                          width: 1.5,
                                                        ),
                                                      ),
                                                      child: ClipOval(
                                                        child: Container(
                                                          width: 84,
                                                          height: 84,
                                                          color: AppColors
                                                              .creamWhite,
                                                          child: photoUrl
                                                                  .isNotEmpty
                                                              ? Image.network(
                                                                  photoUrl,
                                                                  width: 84,
                                                                  height: 84,
                                                                  fit: BoxFit
                                                                      .cover,
                                                                  errorBuilder: (
                                                                    _,
                                                                    _,
                                                                    _,
                                                                  ) =>
                                                                      _defaultAvatar(),
                                                                )
                                                              : _defaultAvatar(),
                                                        ),
                                                      ),
                                                    ),
                                                    if (name != null) ...[
                                                      const SizedBox(
                                                        height: 14,
                                                      ),
                                                      Text(
                                                        name,
                                                        textAlign:
                                                            TextAlign.center,
                                                        style: GoogleFonts
                                                            .playfairDisplay(
                                                          fontSize: 24,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: AppColors
                                                              .darkGreen,
                                                        ),
                                                      ),
                                                    ],
                                                    if (email != null) ...[
                                                      const SizedBox(height: 4),
                                                      Text(
                                                        email,
                                                        textAlign:
                                                            TextAlign.center,
                                                        style:
                                                            GoogleFonts.inter(
                                                          fontSize: 13.5,
                                                          color: AppColors
                                                              .textMedium,
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 16),

                                        // Account Details Card
                                        if (name != null ||
                                            email != null ||
                                            phone != null ||
                                            age != null) ...[
                                          _buildGroupCard(
                                            title: 'Account Details',
                                            rows: [
                                              if (name != null)
                                                (
                                                  Icons.person_outline_rounded,
                                                  'Name',
                                                  name,
                                                  AppColors.babyPink,
                                                  AppColors.accentPink,
                                                ),
                                              if (email != null)
                                                (
                                                  Icons.mail_outline_rounded,
                                                  'Email',
                                                  email,
                                                  AppColors.paleGreenCard,
                                                  AppColors.darkGreen,
                                                ),
                                              if (phone != null)
                                                (
                                                  Icons.phone_outlined,
                                                  'Phone',
                                                  phone,
                                                  const Color(0xFFFFF1E4),
                                                  AppColors.accentOrange,
                                                ),
                                              if (age != null)
                                                (
                                                  Icons.cake_outlined,
                                                  'Age',
                                                  age,
                                                  const Color(0xFFF0EBF8),
                                                  const Color(0xFF7C5CBF),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 16),
                                        ],

                                        // Health & Cycle Information Card
                                        if (heightCm != null ||
                                            weightKg != null ||
                                            diagnosis != null ||
                                            primaryGoal != null ||
                                            cycleLen != null ||
                                            isRegular is bool ||
                                            lastPeriodFormatted != null ||
                                            lastDuration != null) ...[
                                          _buildGroupCard(
                                            title: 'Health & Cycle Information',
                                            rows: [
                                              if (diagnosis != null)
                                                (
                                                  Icons
                                                      .medical_information_outlined,
                                                  'PCOS Status',
                                                  diagnosis,
                                                  AppColors.babyPink,
                                                  AppColors.accentPink,
                                                ),
                                              if (cycleLen != null &&
                                                  cycleLen.isNotEmpty)
                                                (
                                                  Icons.loop_rounded,
                                                  'Usual Cycle Length',
                                                  '$cycleLen days',
                                                  const Color(0xFFF0EBF8),
                                                  const Color(0xFF7C5CBF),
                                                ),
                                              if (isRegular is bool)
                                                (
                                                  Icons.event_repeat_rounded,
                                                  'Cycle Regularity',
                                                  isRegular
                                                      ? 'Regular'
                                                      : 'Irregular',
                                                  const Color(0xFFF0EBF8),
                                                  const Color(0xFF7C5CBF),
                                                ),
                                              if (lastPeriodFormatted != null)
                                                (
                                                  Icons.calendar_today_outlined,
                                                  'Last Period Start',
                                                  lastPeriodFormatted,
                                                  const Color(0xFFFFF1E4),
                                                  AppColors.accentOrange,
                                                ),
                                              if (lastDuration != null &&
                                                  lastDuration.isNotEmpty)
                                                (
                                                  Icons.timelapse_rounded,
                                                  'Last Period Duration',
                                                  '$lastDuration days',
                                                  const Color(0xFFFFF1E4),
                                                  AppColors.accentOrange,
                                                ),
                                              if (heightCm != null)
                                                (
                                                  Icons.height_rounded,
                                                  'Height',
                                                  '$heightCm cm',
                                                  AppColors.paleGreenCard,
                                                  AppColors.darkGreen,
                                                ),
                                              if (weightKg != null)
                                                (
                                                  Icons.monitor_weight_outlined,
                                                  'Weight',
                                                  '$weightKg kg',
                                                  AppColors.paleGreenCard,
                                                  AppColors.darkGreen,
                                                ),
                                              if (primaryGoal != null)
                                                (
                                                  Icons.flag_outlined,
                                                  'Goal',
                                                  primaryGoal,
                                                  AppColors.paleGreenCard,
                                                  AppColors.darkGreen,
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 22),
                                        ],

                                        // Delete My Account Danger Outlined Button
                                        SizedBox(
                                          height: 52,
                                          child: OutlinedButton.icon(
                                            onPressed: _isDeleting
                                                ? null
                                                : _confirmDeleteAccount,
                                            style: OutlinedButton.styleFrom(
                                              backgroundColor: AppColors
                                                  .deepRose
                                                  .withValues(alpha: 0.08),
                                              foregroundColor:
                                                  AppColors.deepRose,
                                              side: BorderSide(
                                                color: AppColors.deepRose
                                                    .withValues(alpha: 0.55),
                                                width: 1.2,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                            ),
                                            icon: _isDeleting
                                                ? const SizedBox(
                                                    width: 18,
                                                    height: 18,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: AppColors.deepRose,
                                                    ),
                                                  )
                                                : const Icon(
                                                    Icons
                                                        .delete_outline_rounded,
                                                    size: 18,
                                                  ),
                                            label: Text(
                                              'Delete My Account',
                                              style: GoogleFonts.inter(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),

                                        // Sign Out Outlined Sage/Olive Button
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
                                                  .withValues(alpha: 0.72),
                                              foregroundColor:
                                                  AppColors.darkGreen,
                                              side: BorderSide(
                                                color: AppColors.darkGreen
                                                    .withValues(alpha: 0.45),
                                                width: 1.2,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                            ),
                                            icon: const Icon(
                                              Icons.logout_rounded,
                                              size: 18,
                                            ),
                                            label: Text(
                                              'Sign Out',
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
                                ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.creamWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete Account?',
          style: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.w700,
            color: AppColors.deepRose,
          ),
        ),
        content: Text(
          'Are you sure you want to permanently delete your account? This action cannot be undone.',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: AppColors.textDark,
          ),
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
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.deepRose,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            child: Text(
              'Delete Account',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ),
        ],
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
          backgroundColor: AppColors.deepRose,
        ),
      );
    }
  }

  Widget _defaultAvatar() {
    return Image.asset(
      'assets/flowers/Woman Embracing a Giant Flower.png',
      width: 84,
      height: 84,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const Icon(
        Icons.person_rounded,
        size: 42,
        color: AppColors.darkGreen,
      ),
    );
  }

  Widget _buildGroupCard({
    required String title,
    required List<(IconData, String, String, Color, Color)> rows,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite.withValues(alpha: 0.96),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                height: 18,
                color: AppColors.borderGrey.withValues(alpha: 0.65),
              ),
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: rows[i].$4,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(rows[i].$1, size: 17, color: rows[i].$5),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    rows[i].$2,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMedium,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    rows[i].$3,
                    textAlign: TextAlign.end,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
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
    switch (trimmed) {
      case 'prefer_not_to_say':
      case 'preferNotToSay':
        return 'Prefer not to say';
      case 'not_diagnosed':
      case 'notDiagnosed':
        return 'Not diagnosed';
      case 'diagnosed':
        return 'Diagnosed';
      default:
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
  }

  String? _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    return DateFormat('MMM d, yyyy').format(parsed);
  }
}
