import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/backend.dart';
import '../../core/providers/notification_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/app_providers.dart';
import '../auth/providers/auth_provider.dart';
import 'providers/dashboard_provider.dart';
import '../cycle/my_cycle_screen.dart';
import '../health/providers/health_data_provider.dart';
import 'user_profile_screen.dart';
import 'widgets/app_bar_header.dart';
import 'widgets/health_score_card.dart';
import 'widgets/health_status_row.dart';
import 'widgets/inline_kyra_card.dart';
import 'widgets/kyra_bluetooth_modal.dart';
import 'widgets/period_cycle_overview_card.dart';
import 'widgets/dashboard_feature_row.dart';
import '../whisper_room/notifications_screen.dart';
import '../health/screens/health_report_screen.dart';
class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({super.key});

  @override
  ConsumerState<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  late final ScrollController _scrollController;
  bool _isKyraExpanded = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final kyraStatus = ref.watch(kyraConnectionProvider);
    final isKyraBusy = kyraStatus == KyraConnectionStatus.connecting ||
        kyraStatus == KyraConnectionStatus.disconnecting;
    final cycleState = ref.watch(cycleProvider);
    final healthScoreState = ref.watch(healthScoreProvider);
    final reminders = ref.watch(remindersProvider);
    final notifications = ref.watch(userNotificationsProvider).valueOrNull ?? const [];
    final hasBadge =
        reminders.any((r) => r.isEnabled) || notifications.any((n) => n.isUnread);

    final firstName = _resolveFirstName(authState);
    final displayName = _resolveDisplayName(authState);
    final avatarUrl = (Backend.auth?.currentUser?.photoURL?.isNotEmpty == true)
        ? Backend.auth!.currentUser!.photoURL!
        : (authState.userProfile?.avatarUrl ?? '');

    return Scaffold(
      backgroundColor: AppColors.creamWhite,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.creamWhite,
          gradient: RadialGradient(
            center: const Alignment(0.0, -0.1),
            radius: 1.0,
            colors: [
              AppColors.blushPinkLight.withValues(alpha: 0.72),
              AppColors.creamWhite,
            ],
            stops: const [0.0, 0.88],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: AppColors.accentPink,
            onRefresh: () async {
              ref.read(cycleProvider.notifier).init();
              ref.read(healthScoreProvider.notifier).init();
              ref.read(healthDataProvider.notifier).loadAll();
            },
            child: SingleChildScrollView(
              controller: _scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                18.0,
                12.0,
                18.0,
                28.0 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. SMALL TOP ROW: Profile & Notification access
                  AppBarHeader(
                    userName: displayName,
                    avatarUrl: avatarUrl,
                    showNotificationBadge: hasBadge,
                    onAvatarTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const UserProfileScreen(),
                        ),
                      );
                    },
                    onNotificationTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => const NotificationsScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),

                  // 2. GREETING + TAPPABLE PINK FLOWER AT TOP RIGHT
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hi, $firstName!',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: AppColors.darkGreen,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'This is your current\nhealth status...',
                              style: GoogleFonts.inter(
                                fontSize: 25,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textDark,
                                height: 1.2,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: () =>
                            setState(() => _isKyraExpanded = !_isKyraExpanded),
                        child: SizedBox(
                          width: 60,
                          height: 60,
                          child: AnimatedRotation(
                            turns: _isKyraExpanded ? 0.5 : 0.0,
                            duration: const Duration(milliseconds: 450),
                            curve: Curves.easeInOutCubic,
                            child: Image.asset(
                              'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.auto_awesome_rounded,
                                color: AppColors.accentPink,
                                size: 36,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // 3. INLINE KYRA CARD (pushes content down when expanded)
                  AnimatedSize(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeInOutCubic,
                    alignment: Alignment.topCenter,
                    child: _isKyraExpanded
                        ? Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: InlineKyraCard(
                              onClose: () =>
                                  setState(() => _isKyraExpanded = false),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 22),

                  // 4. HEALTH STATUS: 4 OVERLAPPING COLORED CARDS + "Connect Kyra" pill
                  HealthStatusRow(
                    connectionStatus: kyraStatus,
                    onConnectKyraTap: () async {
                      if (isKyraBusy) return;
                      if (kyraStatus == KyraConnectionStatus.connected) {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Kyra is connected (demo readings active).',
                              ),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        return;
                      }
                      ref.read(kyraConnectionProvider.notifier).state =
                          KyraConnectionStatus.connecting;
                      final connected = await KyraBluetoothModal.show(context);
                      if (!mounted) return;
                      ref.read(kyraConnectionProvider.notifier).state =
                          connected == true
                              ? KyraConnectionStatus.connected
                              : KyraConnectionStatus.disconnected;
                    },
                    onDisconnectKyraTap: () async {
                      if (isKyraBusy ||
                          kyraStatus != KyraConnectionStatus.connected) {
                        return;
                      }
                      final shouldDisconnect = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: AppColors.creamWhite,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                            side: const BorderSide(color: AppColors.borderGrey),
                          ),
                          title: Text(
                            'Disconnect Kyra?',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkGreen,
                            ),
                          ),
                          content: Text(
                            'Your health dashboard will no longer receive device updates.',
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              height: 1.4,
                              color: AppColors.textMedium,
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: Text(
                                'Cancel',
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMedium,
                                ),
                              ),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(ctx).pop(true),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.accentCoral,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: Text(
                                'Disconnect',
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                      if (shouldDisconnect == true && context.mounted) {
                        ref.read(kyraConnectionProvider.notifier).state =
                            KyraConnectionStatus.disconnecting;
                        await KyraDisconnectModal.show(context);
                        if (!mounted) return;
                        ref.read(kyraConnectionProvider.notifier).state =
                            KyraConnectionStatus.disconnected;
                      }
                    },
                  ),
                  const SizedBox(height: 22),

                  // 5. PERIOD CYCLE OVERVIEW
                  if (cycleState.isLoading)
                    const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.accentPink,
                      ),
                    )
                  else
                    PeriodCycleOverviewCard(
                      hasHistory: cycleState.hasHistory,
                      isCycleLengthKnown: cycleState.isCycleLengthKnown,
                      isRegular: cycleState.isRegular,
                      isOverdue: cycleState.isOverdue,
                      overdueDays: cycleState.overdueDays,
                      predictedNextPeriod: cycleState.predictedNextPeriod,
                      estimatedRangeStart: cycleState.estimatedRangeStart,
                      estimatedRangeEnd: cycleState.estimatedRangeEnd,
                      currentPhase: cycleState.currentPhase,
                      currentDay: cycleState.currentDay,
                      totalDays: cycleState.totalDays,
                      daysUntilNextPeriod: cycleState.daysUntilNextPeriod,
                      fertilityWindow: cycleState.fertilityWindow,
                      daysUntilOvulation: cycleState.daysUntilOvulation,
                      onSaveCycleInfo: ({
                        required lastPeriodStart,
                        required periodDurationDays,
                        usualCycleLength,
                        required isRegular,
                      }) async {
                        await ref
                            .read(cycleProvider.notifier)
                            .saveMissingCycleInfo(
                              lastPeriodStart: lastPeriodStart,
                              periodDurationDays: periodDurationDays,
                              usualCycleLength: usualCycleLength,
                              isRegular: isRegular,
                            );
                      },
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (ctx) => const MyCycleScreen(),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 22),

                  // 6. BODY CONDITION & MOOD: 3 HORIZONTAL CARDS
                  const DashboardFeatureRow(),
                  const SizedBox(height: 22),

                  // 7. HEALTH SCORE CARD
                  HealthScoreCard(
                    score: healthScoreState.score,
                    percentile: healthScoreState.percentile,
                    hasEnoughData: healthScoreState.hasEnoughData,
                    title: 'Health Score',
                    onTap: () =>
                        _showDialogInfo(context, 'Health Score Details'),
                    onViewReportTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const HealthReportScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _resolveDisplayName(AuthState authState) {
    final username = authState.userProfile?.username ?? '';
    if (username.trim().isNotEmpty) {
      return username.trim();
    }

    final email = authState.userProfile?.email ?? authState.user?.email;
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }

    final phone = authState.userProfile?.phone ?? authState.user?.phone;
    if (phone != null && phone.trim().isNotEmpty) {
      return 'User';
    }

    return 'there';
  }

  String _resolveFirstName(AuthState authState) {
    final username = authState.userProfile?.username ?? '';
    if (username.trim().isNotEmpty) {
      return _capitalizeFirst(username.trim().split(RegExp(r'\s+')).first);
    }

    final email = authState.userProfile?.email ?? authState.user?.email;
    if (email != null && email.contains('@')) {
      final localPart = email.split('@').first.trim();
      if (localPart.isNotEmpty) {
        return _capitalizeFirst(localPart.split(RegExp(r'[._-]')).first);
      }
    }

    final phone = authState.userProfile?.phone ?? authState.user?.phone;
    if (phone != null && phone.trim().isNotEmpty) {
      return 'User';
    }

    return 'there';
  }

  String _capitalizeFirst(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }



  void _showProfileDialog(
    BuildContext context,
    WidgetRef ref,
    String userName,
    AuthState authState,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: AppColors.creamWhite,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.primaryGradient,
              ),
              child: const CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.babyPink,
                child: Icon(Icons.person_rounded, color: AppColors.softPurple),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    userName,
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  Text(
                    (authState.userProfile?.email ?? authState.user?.email) ??
                        (authState.userProfile?.phone ?? authState.user?.phone) ??
                        'SYNCO Account',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textMedium,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(height: 20),
            Row(
              children: [
                const Icon(Icons.verified_user_outlined, size: 18, color: AppColors.softPurple),
                const SizedBox(width: 10),
                Text(
                  'Account Status: Active',
                  style: GoogleFonts.inter(fontSize: 13, color: AppColors.textDark),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () {
                Navigator.pop(ctx);
                _confirmDeleteAccount(context, ref);
              },
              child: Row(
                children: [
                  const Icon(Icons.delete_forever_rounded, size: 18, color: AppColors.deepRose),
                  const SizedBox(width: 10),
                  Text(
                    'Delete Account & Data',
                    style: GoogleFonts.inter(
                      fontSize: 13, 
                      color: AppColors.deepRose,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Close',
              style: GoogleFonts.inter(color: AppColors.textMedium),
            ),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(authNotifierProvider.notifier).logout();
            },
            icon: const Icon(Icons.logout_rounded, size: 18, color: Colors.white),
            label: Text(
              'Log Out',
              style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: Colors.white),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.deepRose,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.creamWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete Account?',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            color: AppColors.deepRose,
          ),
        ),
        content: Text(
          'This action is irreversible. All your profile data, chat history, and appointments will be permanently deleted. Do you wish to proceed?',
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
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Delete',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        final authService = ref.read(authServiceProvider);
        await authService.deleteAccount();
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString()),
              backgroundColor: AppColors.deepRose,
            ),
          );
        }
      }
    }
  }

  void _showDialogInfo(BuildContext context, String featureName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          featureName,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Text(
          '$featureName dashboard component tapped.',
          style: GoogleFonts.inter(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}
