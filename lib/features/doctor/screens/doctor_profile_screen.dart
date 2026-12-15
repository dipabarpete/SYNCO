import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/synco_ui.dart';
import '../../../providers/app_providers.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/doctor.dart';
import '../models/doctor_review.dart';
import '../widgets/doctor_profile_widgets.dart';
import 'find_doctor_screen.dart';
import 'hospital_detail_screen.dart';

class DoctorProfileScreen extends ConsumerStatefulWidget {
  final Doctor doctor;

  const DoctorProfileScreen({super.key, required this.doctor});

  @override
  ConsumerState<DoctorProfileScreen> createState() =>
      _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends ConsumerState<DoctorProfileScreen> {
  bool _isFavorite = false;
  bool _bioExpanded = false;
  ConsultationMode? _selectedMode;
  late DateTime _selectedDate;
  String? _selectedSlot;

  late final List<DateTime> _next14Days;

  bool get _supportsOnline {
    final d = widget.doctor;
    return d.mode == ConsultationMode.online ||
        d.availability.toLowerCase().contains('online') ||
        d.availabilitySlots.any(
          (s) => s['mode'] == 'online' || s['mode'] == 'both',
        );
  }

  bool get _supportsClinic => widget.doctor.isOfflineConsultant;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _next14Days = List.generate(14, (i) => today.add(Duration(days: i)));
    _selectedDate = _next14Days.firstWhere(
      _isDateAvailable,
      orElse: () => _next14Days.first,
    );
    _selectedMode = _supportsOnline
        ? ConsultationMode.online
        : (_supportsClinic ? ConsultationMode.offline : widget.doctor.mode);
  }

  bool _isDateAvailable(DateTime date) {
    final days = widget.doctor.availableDays;
    if (days.isEmpty) return true;
    const shortNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final target = shortNames[date.weekday - 1].toLowerCase();
    return days.any((d) => d.trim().toLowerCase().startsWith(target));
  }

  List<String> _slotsForSelectedDate() {
    if (!_isDateAvailable(_selectedDate)) return const [];
    final raw = widget.doctor.timeSlots.isNotEmpty
        ? widget.doctor.timeSlots
        : const ['10:00 AM', '11:00 AM', '04:00 PM', '05:00 PM'];
    return raw;
  }

  bool _isPastSlotToday(String slot) {
    final now = DateTime.now();
    if (_selectedDate.year != now.year ||
        _selectedDate.month != now.month ||
        _selectedDate.day != now.day) {
      return false;
    }
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)?$',
      caseSensitive: false,
    ).firstMatch(slot.trim());
    if (match == null) return false;
    var h = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    final mer = match.group(3)?.toUpperCase();
    if (mer == 'PM' && h < 12) h += 12;
    if (mer == 'AM' && h == 12) h = 0;
    final slotDt = DateTime(now.year, now.month, now.day, h, m);
    return slotDt.isBefore(now);
  }

  int _slotHour(String slot) {
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)?$',
      caseSensitive: false,
    ).firstMatch(slot.trim());
    if (match == null) return 10;
    var h = int.parse(match.group(1)!);
    final mer = match.group(3)?.toUpperCase();
    if (mer == 'PM' && h < 12) h += 12;
    if (mer == 'AM' && h == 12) h = 0;
    return h;
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.doctor;
    final reviewsAsync = ref.watch(doctorReviewsProvider(doc.id));
    final hospitals = ref.watch(hospitalsStreamProvider).valueOrNull ?? const [];
    final linkedHospital = hospitals
        .where(
          (h) =>
              h.doctorIds.contains(doc.id) ||
              (doc.clinicName != null &&
                  h.name.toLowerCase() == doc.clinicName!.toLowerCase()),
        )
        .firstOrNull;

    final reviews = reviewsAsync.valueOrNull ?? const <DoctorReview>[];
    final reviewStats = DoctorReview.computeStats(reviews);
    final displayRating = (reviewStats.count > 0 && reviewStats.average != null)
        ? reviewStats.average!
        : doc.rating;
    final displayReviewCount =
        reviewStats.count > 0 ? reviewStats.count : doc.reviewCount;

    final screenHeight = MediaQuery.sizeOf(context).height;
    final heroHeight = (screenHeight * 0.34).clamp(240.0, 310.0);
    final bottomSafe = MediaQuery.paddingOf(context).bottom;

    final isoDate = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final allSlots = _slotsForSelectedDate();
    final morningSlots = allSlots.where((s) => _slotHour(s) < 12).toList();
    final afternoonSlots =
        allSlots.where((s) => _slotHour(s) >= 12 && _slotHour(s) < 17).toList();
    final eveningSlots = allSlots.where((s) => _slotHour(s) >= 17).toList();

    final canBook = _selectedMode != null && _selectedSlot != null;
    final summaryText = canBook
        ? '${DateFormat('d MMM').format(_selectedDate)}, $_selectedSlot · ${_selectedMode == ConsultationMode.online ? 'Online' : 'Clinic'}'
        : 'Select mode, date & slot';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: SyncoFloralBackground(
        showFlowers: false,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  // 1. Collapsing Hero Header (~35% height)
                  SliverAppBar(
                    pinned: true,
                    expandedHeight: heroHeight,
                    backgroundColor: AppColors.creamWhite,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    leadingWidth: 64,
                    leading: Padding(
                      padding: const EdgeInsets.only(left: 14),
                      child: Center(
                        child: _HeroCircleButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ),
                    actions: [
                      _HeroCircleButton(
                        icon: _isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        iconColor: _isFavorite
                            ? AppColors.accentPink
                            : AppColors.textDark,
                        onTap: () =>
                            setState(() => _isFavorite = !_isFavorite),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: _HeroCircleButton(
                          icon: Icons.share_outlined,
                          onTap: () => SharePlus.instance.share(
                            ShareParams(
                              text:
                                  '${doc.name} (${doc.specialization}) on SYNCO — ₹${doc.consultationFee}/consult',
                            ),
                          ),
                        ),
                      ),
                    ],
                    flexibleSpace: FlexibleSpaceBar(
                      collapseMode: CollapseMode.parallax,
                      titlePadding: const EdgeInsets.only(
                        left: 64,
                        right: 104,
                        bottom: 14,
                      ),
                      title: LayoutBuilder(
                        builder: (context, constraints) {
                          final collapsed = constraints.maxHeight <=
                              kToolbarHeight +
                                  MediaQuery.paddingOf(context).top +
                                  24;
                          if (!collapsed) return const SizedBox.shrink();
                          return Text(
                            doc.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkGreen,
                            ),
                          );
                        },
                      ),
                      background: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(32),
                        ),
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0xFFFFEAF2),
                                Color(0xFFF7B8CC),
                              ],
                            ),
                          ),
                          child: Center(
                            child: Hero(
                              tag: 'doctor_avatar_${doc.id}',
                              child: (doc.photoUrl != null &&
                                      doc.photoUrl!.isNotEmpty)
                                  ? Image.network(
                                      doc.photoUrl!,
                                      width: double.infinity,
                                      height: double.infinity,
                                      fit: BoxFit.cover,
                                    )
                                  : Container(
                                      width: 108,
                                      height: 108,
                                      decoration: BoxDecoration(
                                        color: AppColors.pureWhite
                                            .withValues(alpha: 0.92),
                                        shape: BoxShape.circle,
                                        boxShadow: const [
                                          BoxShadow(
                                            color: AppColors.shadowColor,
                                            blurRadius: 16,
                                            offset: Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: Center(
                                        child: Text(
                                          doc.initials,
                                          style: GoogleFonts.playfairDisplay(
                                            fontSize: 36,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.darkGreen,
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Body Content
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      12,
                      16,
                      116 + bottomSafe,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        // Overlapping Info Card
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite,
                            borderRadius: BorderRadius.circular(24),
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
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      doc.name,
                                      style: GoogleFonts.playfairDisplay(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                  ),
                                  if (doc.isVerified)
                                    const Icon(
                                      Icons.verified_rounded,
                                      size: 20,
                                      color: AppColors.accentPink,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                doc.specialization,
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkGreen,
                                ),
                              ),
                              if (doc.qualifications.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  doc.qualifications.join(', '),
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    color: AppColors.textMedium,
                                  ),
                                ),
                              ],
                              if (doc.clinicName != null &&
                                  doc.clinicName!.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.location_on_outlined,
                                      size: 15,
                                      color: AppColors.accentPink,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        doc.clinicName!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 12.5,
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
                        ),
                        const SizedBox(height: 16),

                        // 2. Quick Stats
                        Row(
                          children: [
                            Expanded(
                              child: ProfileStatTile(
                                icon: Icons.workspace_premium_outlined,
                                value: doc.experience.isNotEmpty
                                    ? doc.experience
                                    : '5+ yrs',
                                label: 'Experience',
                                pastelTint: const Color(0xFFFFF4E8),
                                iconColor: AppColors.accentOrange,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ProfileStatTile(
                                icon: Icons.star_rounded,
                                value: displayRating > 0
                                    ? displayRating.toStringAsFixed(1)
                                    : 'New',
                                label: '$displayReviewCount reviews',
                                pastelTint: const Color(0xFFFDF0F4),
                                iconColor: AppColors.accentPink,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ProfileStatTile(
                                icon: Icons.people_outline_rounded,
                                value: '${doc.consultationsCount}+',
                                label: 'Patients',
                                pastelTint: AppColors.paleGreenCard,
                                iconColor: AppColors.darkGreen,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // 3. About
                        const ProfileSectionHeader(title: 'About'),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite,
                            borderRadius: BorderRadius.circular(24),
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
                              Text(
                                doc.about.isNotEmpty
                                    ? doc.about
                                    : '${doc.name} specializes in ${doc.specialization} with a calm, patient-centered approach.',
                                maxLines: _bioExpanded ? null : 3,
                                overflow: _bioExpanded
                                    ? TextOverflow.visible
                                    : TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  color: AppColors.textMedium,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              GestureDetector(
                                onTap: () => setState(
                                  () => _bioExpanded = !_bioExpanded,
                                ),
                                child: Text(
                                  _bioExpanded ? 'Read less' : 'Read more',
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.accentPink,
                                  ),
                                ),
                              ),
                              if (doc.languages.isNotEmpty ||
                                  doc.specializationList.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final lang in doc.languages)
                                      _TagChip(
                                        label: lang,
                                        bgColor: AppColors.paleGreenCard,
                                      ),
                                    for (final spec in doc.specializationList)
                                      _TagChip(
                                        label: spec,
                                        bgColor: AppColors.babyPink,
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // 4. Consultation Options
                        const ProfileSectionHeader(title: 'Consultation Options'),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            if (_supportsOnline)
                              Expanded(
                                child: ProfileModeCard(
                                  mode: ConsultationMode.online,
                                  fee: doc.consultationFee,
                                  selected:
                                      _selectedMode == ConsultationMode.online,
                                  onTap: () => setState(
                                    () => _selectedMode =
                                        ConsultationMode.online,
                                  ),
                                ),
                              ),
                            if (_supportsOnline && _supportsClinic)
                              const SizedBox(width: 12),
                            if (_supportsClinic)
                              Expanded(
                                child: ProfileModeCard(
                                  mode: ConsultationMode.offline,
                                  fee: doc.consultationFee,
                                  selected:
                                      _selectedMode == ConsultationMode.offline,
                                  onTap: () => setState(
                                    () => _selectedMode =
                                        ConsultationMode.offline,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // 5. Clinic / Hospital Card
                        if (_supportsClinic &&
                            (doc.clinicName != null ||
                                doc.clinicLocation != null)) ...[
                          const ProfileSectionHeader(title: 'Clinic & Hospital'),
                          const SizedBox(height: 10),
                          ClinicCard(
                            name: doc.clinicName ??
                                linkedHospital?.name ??
                                'Partner Clinic',
                            address: doc.clinicLocation ??
                                linkedHospital?.address ??
                                '',
                            timings: linkedHospital?.timings ?? '',
                            phone: linkedHospital?.phone ?? '',
                            onOpenHospital: linkedHospital == null
                                ? null
                                : () => Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) => HospitalDetailScreen(
                                          hospital: linkedHospital,
                                        ),
                                      ),
                                    ),
                            onDirections: () {
                              final query = Uri.encodeComponent(
                                '${doc.clinicName ?? ''} ${doc.clinicLocation ?? 'Indore'}',
                              );
                              launchUrl(
                                Uri.parse(
                                  'https://www.google.com/maps/search/?api=1&query=$query',
                                ),
                                mode: LaunchMode.externalApplication,
                              );
                            },
                            onCall: (linkedHospital?.phone ?? '').isEmpty
                                ? null
                                : () => launchUrl(
                                      Uri.parse('tel:${linkedHospital!.phone}'),
                                    ),
                          ),
                          const SizedBox(height: 20),
                        ],

                        // 6. Date + Slot Picker
                        const ProfileSectionHeader(title: 'Select Date & Time'),
                        const SizedBox(height: 10),
                        ProfileDateStrip(
                          dates: _next14Days,
                          selectedDate: _selectedDate,
                          isAvailable: _isDateAvailable,
                          onSelected: (d) => setState(() {
                            _selectedDate = d;
                            _selectedSlot = null;
                          }),
                        ),
                        const SizedBox(height: 14),
                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: FirebaseFirestore.instance
                              .collection('bookings')
                              .where('doctorId', isEqualTo: doc.id)
                              .where('date', isEqualTo: isoDate)
                              .snapshots(),
                          builder: (context, snap) {
                            final bookedSlots = <String>{};
                            if (snap.hasData) {
                              for (final d in snap.data!.docs) {
                                final data = d.data();
                                final st = data['status']?.toString() ?? '';
                                if (st != 'cancelled' && st != 'declined') {
                                  final t = data['time']?.toString() ?? '';
                                  if (t.isNotEmpty) bookedSlots.add(t);
                                }
                              }
                            }

                            if (allSlots.isEmpty) {
                              return Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: AppColors.pureWhite,
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: Text(
                                  'No slots available on this day. Try another date 🌸',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: AppColors.textMedium,
                                  ),
                                ),
                              );
                            }

                            return Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.pureWhite,
                                borderRadius: BorderRadius.circular(24),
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
                                  if (morningSlots.isNotEmpty)
                                    _SlotGroup(
                                      title: 'Morning',
                                      slots: morningSlots,
                                      selectedSlot: _selectedSlot,
                                      bookedSlots: bookedSlots,
                                      isPast: _isPastSlotToday,
                                      onSelect: (s) =>
                                          setState(() => _selectedSlot = s),
                                    ),
                                  if (afternoonSlots.isNotEmpty)
                                    _SlotGroup(
                                      title: 'Afternoon',
                                      slots: afternoonSlots,
                                      selectedSlot: _selectedSlot,
                                      bookedSlots: bookedSlots,
                                      isPast: _isPastSlotToday,
                                      onSelect: (s) =>
                                          setState(() => _selectedSlot = s),
                                    ),
                                  if (eveningSlots.isNotEmpty)
                                    _SlotGroup(
                                      title: 'Evening',
                                      slots: eveningSlots,
                                      selectedSlot: _selectedSlot,
                                      bookedSlots: bookedSlots,
                                      isPast: _isPastSlotToday,
                                      onSelect: (s) =>
                                          setState(() => _selectedSlot = s),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 20),

                        // 7. Reviews
                        ProfileSectionHeader(
                          title: 'Reviews',
                          actionLabel:
                              reviews.isNotEmpty ? 'See all' : null,
                          onActionTap: reviews.isNotEmpty
                              ? () => _showAllReviewsSheet(reviews)
                              : null,
                        ),
                        const SizedBox(height: 10),
                        if (reviews.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: AppColors.pureWhite,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Text(
                              'No reviews yet',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: AppColors.textMedium,
                              ),
                            ),
                          )
                        else ...[
                          _RatingSummaryCard(
                            average: displayRating,
                            count: displayReviewCount,
                            reviews: reviews,
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 118,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: reviews.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (_, i) =>
                                  ProfileReviewCard(review: reviews[i]),
                            ),
                          ),
                        ],
                      ]),
                    ),
                  ),
                ],
              ),

              // 8. Sticky Floating Booking Bar
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ProfileBookingBar(
                  fee: doc.consultationFee,
                  selectionSummary: summaryText,
                  canBook: canBook,
                  onBookTap: _openConfirmSheet,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAllReviewsSheet(List<DoctorReview> reviews) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.creamWhite,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderGrey,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Patient Reviews',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: reviews.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => SizedBox(
                      height: 112,
                      child: ProfileReviewCard(review: reviews[i]),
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

  void _openConfirmSheet() {
    if (_selectedMode == null || _selectedSlot == null) return;
    final isoDate = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final reasonController = TextEditingController();
    var selectedChip = '';
    var isSubmitting = false;
    var isSuccess = false;
    String? errorMsg;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Container(
            decoration: const BoxDecoration(
              color: AppColors.creamWhite,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  24 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: isSuccess
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 12),
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 56,
                            color: AppColors.accentPink,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Booked 🌸',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkGreen,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Your appointment request has been sent to ${widget.doctor.name}.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              color: AppColors.textMedium,
                            ),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                Navigator.of(context).pop();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accentPink,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: const Text('Done'),
                            ),
                          ),
                        ],
                      )
                    : SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                              child: Container(
                                width: 44,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: AppColors.borderGrey,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Confirm Booking',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                color: AppColors.darkGreen,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.pureWhite,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.doctor.name,
                                    style: GoogleFonts.playfairDisplay(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${DateFormat('d MMM, y').format(_selectedDate)} · $_selectedSlot · ${_selectedMode == ConsultationMode.online ? 'Online' : 'Clinic'}',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.darkGreen,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Fee: ₹${widget.doctor.consultationFee}',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.accentPink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Reason for visit (optional)',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.darkGreen,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                'PCOS',
                                'Irregular periods',
                                'Pregnancy planning',
                                'Other',
                              ].map((chip) {
                                final active = selectedChip == chip;
                                return GestureDetector(
                                  onTap: () => setSheetState(() {
                                    selectedChip = chip;
                                    if (chip != 'Other') {
                                      reasonController.text = chip;
                                    }
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? AppColors.accentPink
                                          : AppColors.pureWhite,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      chip,
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: active
                                            ? Colors.white
                                            : AppColors.textDark,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: reasonController,
                              maxLines: 2,
                              decoration: InputDecoration(
                                hintText: 'Add a short note for the doctor...',
                                filled: true,
                                fillColor: AppColors.pureWhite,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(18),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                            if (errorMsg != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                errorMsg!,
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentCoral,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton(
                                onPressed: isSubmitting
                                    ? null
                                    : () async {
                                        setSheetState(() {
                                          isSubmitting = true;
                                          errorMsg = null;
                                        });
                                        try {
                                          await _confirmBookingTransaction(
                                            isoDate: isoDate,
                                            slot: _selectedSlot!,
                                            mode: _selectedMode ==
                                                    ConsultationMode.online
                                                ? 'online'
                                                : 'offline',
                                            issue: reasonController.text.trim(),
                                          );
                                          setSheetState(() {
                                            isSubmitting = false;
                                            isSuccess = true;
                                          });
                                        } catch (e) {
                                          setSheetState(() {
                                            isSubmitting = false;
                                            errorMsg = e
                                                .toString()
                                                .replaceFirst('Exception: ', '');
                                          });
                                        }
                                      },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.accentPink,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                child: isSubmitting
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        'Confirm Booking',
                                        style: GoogleFonts.inter(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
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
        },
      ),
    );
  }

  /// Transactionally writes a booking into `bookings`, preventing double-booking.
  Future<void> _confirmBookingTransaction({
    required String isoDate,
    required String slot,
    required String mode,
    required String issue,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Please sign in to book an appointment.');
    }
    final profile = ref.read(authNotifierProvider).userProfile;
    final patientName =
        (profile?.username ?? '').isNotEmpty ? profile!.username : 'Patient';

    final db = FirebaseFirestore.instance;
    final existing = await db
        .collection('bookings')
        .where('doctorId', isEqualTo: widget.doctor.id)
        .where('date', isEqualTo: isoDate)
        .where('time', isEqualTo: slot)
        .get();

    final hasConflict = existing.docs.any((d) {
      final s = d.data()['status']?.toString() ?? '';
      return s != 'cancelled' && s != 'declined';
    });
    if (hasConflict) {
      throw Exception('This slot was just booked. Please pick another time.');
    }

    final docRef = db.collection('bookings').doc();
    await db.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      if (snap.exists) {
        throw Exception('Duplicate booking detected. Please retry.');
      }
      tx.set(docRef, {
        'userId': user.uid,
        'doctorId': widget.doctor.id,
        'date': isoDate,
        'time': slot,
        'mode': mode,
        'fee': widget.doctor.consultationFee,
        'patientName': patientName,
        if (issue.isNotEmpty) 'issue': issue,
        'status': 'requested',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'requestedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}

class _HeroCircleButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _HeroCircleButton({
    required this.icon,
    this.iconColor = AppColors.textDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.pureWhite,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: AppColors.shadowColor,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 19, color: iconColor),
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;
  final Color bgColor;

  const _TagChip({required this.label, required this.bgColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textDark,
        ),
      ),
    );
  }
}

class _SlotGroup extends StatelessWidget {
  final String title;
  final List<String> slots;
  final String? selectedSlot;
  final Set<String> bookedSlots;
  final bool Function(String slot) isPast;
  final ValueChanged<String> onSelect;

  const _SlotGroup({
    required this.title,
    required this.slots,
    required this.selectedSlot,
    required this.bookedSlots,
    required this.isPast,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: slots.map((slot) {
              final disabled = bookedSlots.contains(slot) || isPast(slot);
              final selected = !disabled && selectedSlot == slot;
              return GestureDetector(
                onTap: disabled ? null : () => onSelect(slot),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.accentPink
                        : (disabled
                            ? AppColors.borderGrey.withValues(alpha: 0.35)
                            : AppColors.paleGreenCard),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    slot,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? Colors.white
                          : (disabled
                              ? AppColors.textLight
                              : AppColors.textDark),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _RatingSummaryCard extends StatelessWidget {
  final double average;
  final int count;
  final List<DoctorReview> reviews;

  const _RatingSummaryCard({
    required this.average,
    required this.count,
    required this.reviews,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                average.toStringAsFixed(1),
                style: GoogleFonts.playfairDisplay(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
              Text(
                '$count reviews',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: AppColors.textMedium,
                ),
              ),
            ],
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              children: [5, 4, 3, 2, 1].map((star) {
                final starCount =
                    reviews.where((r) => r.rating.round() == star).length;
                final ratio = count > 0 ? starCount / count : 0.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Text(
                        '$star★',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMedium,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 5,
                            backgroundColor: AppColors.creamWhite,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.accentPink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
