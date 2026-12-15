import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/synco_ui.dart';
import '../../../providers/app_providers.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/appointment.dart';
import '../models/doctor.dart';
import '../widgets/find_doctor_ui_widgets.dart';
import 'booking_screen.dart';
import 'doctor_profile_screen.dart';
import 'hospital_detail_screen.dart';
import 'patient_consultation_screen.dart';
import 'review_doctor_screen.dart';

/// Public hospitals stream from Firestore `hospitals` collection.
final hospitalsStreamProvider =
    StreamProvider<List<HospitalDirectoryItem>>((ref) {
  return FirebaseFirestore.instance.collection('hospitals').snapshots().map(
        (snap) => snap.docs
            .map((d) => HospitalDirectoryItem.fromMap(d.id, d.data()))
            .toList(),
      );
});

enum _DoctorSort { suggested, nearby, topRated, lowestFee }

extension _DoctorSortX on _DoctorSort {
  String get label {
    switch (this) {
      case _DoctorSort.suggested:
        return 'Suggested';
      case _DoctorSort.nearby:
        return 'Nearby';
      case _DoctorSort.topRated:
        return 'Top Rated';
      case _DoctorSort.lowestFee:
        return 'Lowest Fee';
    }
  }
}

enum _BookingFilter { upcoming, completed, cancelled }

extension _BookingFilterX on _BookingFilter {
  String get label {
    switch (this) {
      case _BookingFilter.upcoming:
        return 'Upcoming';
      case _BookingFilter.completed:
        return 'Completed';
      case _BookingFilter.cancelled:
        return 'Cancelled';
    }
  }
}

class FindDoctorScreen extends ConsumerStatefulWidget {
  const FindDoctorScreen({super.key});

  @override
  ConsumerState<FindDoctorScreen> createState() => _FindDoctorScreenState();
}

class _FindDoctorScreenState extends ConsumerState<FindDoctorScreen> {
  final TextEditingController _searchController = TextEditingController();
  int _activeTab = 0; // 0: Doctors, 1: Hospitals, 2: Bookings
  ConsultationMode? _selectedMode;
  String _query = '';
  String _selectedSpecialty = 'All';
  String? _selectedGender;
  String? _selectedLanguage;
  int? _maxFee;
  double? _minRating;
  bool _onlyAvailableToday = false;
  _DoctorSort _sort = _DoctorSort.suggested;
  _BookingFilter _bookingFilter = _BookingFilter.upcoming;

  static const List<String> _specialties = [
    'All',
    'Gynecologist',
    'PCOS Specialist',
    'Fertility',
    'Nutritionist',
    'Mental Health',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _selectedMode != null ||
      _selectedSpecialty != 'All' ||
      _selectedGender != null ||
      _selectedLanguage != null ||
      _maxFee != null ||
      _minRating != null ||
      _onlyAvailableToday ||
      _query.trim().isNotEmpty;

  void _clearAllFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _selectedMode = null;
      _selectedSpecialty = 'All';
      _selectedGender = null;
      _selectedLanguage = null;
      _maxFee = null;
      _minRating = null;
      _onlyAvailableToday = false;
    });
  }

  /// Dedupe doctors by ID, apply active filters, and sort once.
  List<Doctor> _filterAndSortDoctors(
    List<Doctor> rawDoctors,
    List<String> userConcerns,
  ) {
    final seenIds = <String>{};
    final q = _query.trim().toLowerCase();

    final filtered = <Doctor>[];
    for (final doctor in rawDoctors) {
      if (!seenIds.add(doctor.id)) continue;

      if (_selectedMode != null) {
        if (_selectedMode == ConsultationMode.online &&
            doctor.mode != ConsultationMode.online &&
            !doctor.availability.toLowerCase().contains('online') &&
            !doctor.availabilitySlots.any(
              (s) => s['mode'] == 'online' || s['mode'] == 'both',
            )) {
          continue;
        }
        if (_selectedMode == ConsultationMode.offline &&
            !doctor.isOfflineConsultant) {
          continue;
        }
      }

      if (_selectedSpecialty != 'All') {
        final specTarget = _selectedSpecialty.toLowerCase();
        final matchesSpec =
            doctor.specialization.toLowerCase().contains(specTarget) ||
                doctor.specializations.any(
                  (s) => s.toLowerCase().contains(specTarget),
                );
        if (!matchesSpec) continue;
      }

      if (_selectedGender != null &&
          (doctor.gender ?? '').toLowerCase() !=
              _selectedGender!.toLowerCase()) {
        continue;
      }

      if (_selectedLanguage != null &&
          !doctor.languages.any(
            (l) => l.toLowerCase() == _selectedLanguage!.toLowerCase(),
          )) {
        continue;
      }

      if (_maxFee != null && doctor.consultationFee > _maxFee!) {
        continue;
      }

      if (_minRating != null && doctor.rating < _minRating!) {
        continue;
      }

      if (_onlyAvailableToday && doctor.availableDays.isEmpty) {
        continue;
      }

      if (q.isNotEmpty) {
        final matchesName = doctor.name.toLowerCase().contains(q);
        final matchesSpec = doctor.specialization.toLowerCase().contains(q) ||
            doctor.specializations.any((s) => s.toLowerCase().contains(q));
        final matchesClinic =
            (doctor.clinicName ?? '').toLowerCase().contains(q) ||
                (doctor.clinicLocation ?? '').toLowerCase().contains(q);
        if (!matchesName && !matchesSpec && !matchesClinic) continue;
      }

      filtered.add(doctor);
    }

    int parseExpYears(String exp) {
      final match = RegExp(r'\d+').firstMatch(exp);
      return match != null ? int.tryParse(match.group(0)!) ?? 0 : 0;
    }

    double suggestedScore(Doctor d) {
      var score = d.rating * 10 + parseExpYears(d.experience) * 0.5;
      final specLower =
          '${d.specialization} ${d.specializations.join(' ')}'.toLowerCase();
      for (final concern in userConcerns) {
        if (concern.trim().isNotEmpty &&
            specLower.contains(concern.trim().toLowerCase())) {
          score += 8;
        }
      }
      if (specLower.contains('pcos') || specLower.contains('gynecolog')) {
        score += 4;
      }
      return score;
    }

    filtered.sort((a, b) {
      switch (_sort) {
        case _DoctorSort.suggested:
          return suggestedScore(b).compareTo(suggestedScore(a));
        case _DoctorSort.nearby:
          final distA = a.distanceKm ?? 9999.0;
          final distB = b.distanceKm ?? 9999.0;
          return distA.compareTo(distB);
        case _DoctorSort.topRated:
          return b.rating.compareTo(a.rating);
        case _DoctorSort.lowestFee:
          return a.consultationFee.compareTo(b.consultationFee);
      }
    });

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final doctorsAsync = ref.watch(doctorsProvider);
    final hospitalsAsync = ref.watch(hospitalsStreamProvider);
    final appointmentsAsync = ref.watch(appointmentsProvider);
    final profile = ref.watch(authNotifierProvider).userProfile;
    final userConcerns = profile?.currentConcerns ?? const <String>[];

    final allBookings = appointmentsAsync.valueOrNull ?? const <Appointment>[];
    final upcomingCount = allBookings
        .where(
          (a) =>
              a.status == AppointmentStatus.requested ||
              a.status == AppointmentStatus.confirmed,
        )
        .length;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: SyncoFloralBackground(
        customFlowers: const [
          SyncoFlowerPlacement(
            assetPath: 'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
            top: 96,
            right: -28,
            size: 74,
            opacity: 0.45,
          ),
        ],
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // 1. Header
                FindDoctorAppHeader(
                  title: 'Find a Doctor',
                  onCalendarTap: () => setState(() => _activeTab = 2),
                  onBellTap: _showNotifications,
                ),

                // 2. Search + Specialty Chips (Doctors & Hospitals tabs only)
                if (_activeTab != 2) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: FindDoctorSearchBar(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      onFilterTap: _openFilterSheet,
                      hasActiveFilters: _hasActiveFilters,
                    ),
                  ),
                  SpecialtyChips(
                    specialties: _specialties,
                    selected: _selectedSpecialty,
                    onSelected: (s) => setState(() => _selectedSpecialty = s),
                  ),
                  const SizedBox(height: 12),
                ],

                // 3. Top-Level Segmented Control: Doctors | Hospitals | Bookings
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ConsultTopTabs(
                    selectedIndex: _activeTab,
                    upcomingCount: upcomingCount,
                    onChanged: (idx) => setState(() => _activeTab = idx),
                  ),
                ),
                const SizedBox(height: 12),

                // 4. Tab Views (IndexedStack preserves scroll position & state)
                Expanded(
                  child: IndexedStack(
                    index: _activeTab,
                    children: [
                      _buildDoctorsTab(doctorsAsync, userConcerns),
                      _buildHospitalsTab(hospitalsAsync),
                      _buildBookingsTab(appointmentsAsync),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDoctorsTab(
    AsyncValue<List<Doctor>> doctorsAsync,
    List<String> userConcerns,
  ) {
    final bottomPadding = 120 + MediaQuery.paddingOf(context).bottom;

    return ListView(
      key: const PageStorageKey('consult_doctors_tab'),
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPadding),
      children: [
        ConsultModeSelector(
          selectedMode: _selectedMode,
          onChanged: (m) => setState(() => _selectedMode = m),
        ),
        const SizedBox(height: 12),

        // Single-select Sort Chips
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _DoctorSort.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final s = _DoctorSort.values[index];
              final selected = s == _sort;
              return GestureDetector(
                onTap: () => setState(() => _sort = s),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.accentPink
                        : AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    s.label,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : AppColors.textDark,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        doctorsAsync.when(
          loading: () => const Column(
            children: [
              DoctorSkeletonCard(),
              DoctorSkeletonCard(),
              DoctorSkeletonCard(),
            ],
          ),
          error: (_, _) => _buildRetryCard(
            title: 'Could not load doctors',
            onRetry: () => ref.invalidate(doctorsProvider),
          ),
          data: (rawDoctors) {
            final doctors = _filterAndSortDoctors(rawDoctors, userConcerns);
            final missingDistances =
                _sort == _DoctorSort.nearby &&
                    doctors.every((d) => d.distanceKm == null);

            if (doctors.isEmpty) {
              return DoctorEmptyState(onClearFilters: _clearAllFilters);
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (missingDistances)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Enable location to see nearby doctors',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textMedium,
                      ),
                    ),
                  ),
                for (final doc in doctors)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FindDoctorCard(
                      doctor: doc,
                      onTap: () => _openProfile(doc),
                      onBook: () => _openBooking(doc),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildHospitalsTab(
    AsyncValue<List<HospitalDirectoryItem>> hospitalsAsync,
  ) {
    final bottomPadding = 120 + MediaQuery.paddingOf(context).bottom;

    return ListView(
      key: const PageStorageKey('consult_hospitals_tab'),
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPadding),
      children: [
        hospitalsAsync.when(
          loading: () => const Column(
            children: [
              DoctorSkeletonCard(),
              DoctorSkeletonCard(),
            ],
          ),
          error: (_, _) => _buildRetryCard(
            title: 'Could not load hospitals',
            onRetry: () => ref.invalidate(hospitalsStreamProvider),
          ),
          data: (hospitals) {
            final q = _query.trim().toLowerCase();
            final visible = hospitals.where((h) {
              final matchesQuery = q.isEmpty ||
                  h.name.toLowerCase().contains(q) ||
                  h.city.toLowerCase().contains(q) ||
                  h.specialties.any((s) => s.toLowerCase().contains(q));
              final matchesSpec = _selectedSpecialty == 'All' ||
                  h.specialties.any(
                    (s) => s
                        .toLowerCase()
                        .contains(_selectedSpecialty.toLowerCase().split(' ').first),
                  );
              return matchesQuery && matchesSpec;
            }).toList();

            if (visible.isEmpty) {
              return DoctorEmptyState(onClearFilters: _clearAllFilters);
            }

            return Column(
              children: visible
                  .map(
                    (h) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: HospitalCard(
                        hospital: h,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => HospitalDetailScreen(hospital: h),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBookingsTab(AsyncValue<List<Appointment>> appointmentsAsync) {
    final bottomPadding = 120 + MediaQuery.paddingOf(context).bottom;

    return ListView(
      key: const PageStorageKey('consult_bookings_tab'),
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPadding),
      children: [
        // Sub-filter chips: Upcoming, Completed, Cancelled
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _BookingFilter.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final f = _BookingFilter.values[index];
              final selected = f == _bookingFilter;
              return GestureDetector(
                onTap: () => setState(() => _bookingFilter = f),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.accentPink
                        : AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    f.label,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : AppColors.textDark,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        appointmentsAsync.when(
          loading: () => const Column(
            children: [
              DoctorSkeletonCard(),
              DoctorSkeletonCard(),
            ],
          ),
          error: (_, _) => _buildRetryCard(
            title: 'Could not load bookings',
            onRetry: () => ref.invalidate(appointmentsProvider),
          ),
          data: (all) {
            final sorted = [...all]..sort((a, b) => a.date.compareTo(b.date));
            final filtered = sorted.where((a) {
              switch (_bookingFilter) {
                case _BookingFilter.upcoming:
                  return a.status == AppointmentStatus.requested ||
                      a.status == AppointmentStatus.confirmed;
                case _BookingFilter.completed:
                  return a.status == AppointmentStatus.completed;
                case _BookingFilter.cancelled:
                  return a.status == AppointmentStatus.cancelled ||
                      a.status == AppointmentStatus.declined;
              }
            }).toList();

            if (filtered.isEmpty) {
              final emptyLabel = switch (_bookingFilter) {
                _BookingFilter.upcoming =>
                  'No upcoming bookings. Find a doctor to book 🌸',
                _BookingFilter.completed =>
                  'No completed consultations yet 🌸',
                _BookingFilter.cancelled => 'No cancelled bookings 🌸',
              };
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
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
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: AppColors.babyPink,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.calendar_today_rounded,
                        size: 22,
                        color: AppColors.accentPink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      emptyLabel,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => setState(() => _activeTab = 0),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPink,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: Text(
                        'Browse Doctors',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            return Column(
              children: filtered
                  .map(
                    (a) => BookingCard(
                      appointment: a,
                      onJoin: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => PatientConsultationScreen(
                            appointmentId: a.id,
                          ),
                        ),
                      ),
                      onReschedule: () => _openBooking(a.doctor),
                      onCancel: () => _confirmCancelBooking(a),
                      onBookAgain: () => _openBooking(a.doctor),
                      onRate: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => ReviewDoctorScreen(appointment: a),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildRetryCard({
    required String title,
    required VoidCallback onRetry,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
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
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 36,
            color: AppColors.accentCoral,
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: onRetry,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentPink,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  void _confirmCancelBooking(Appointment appointment) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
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
                  'Cancel booking?',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Cancel your appointment with ${appointment.doctor.name} on ${appointment.formattedDateShort} at ${appointment.slot}?',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    color: AppColors.textMedium,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.darkGreen,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: const Text('Keep'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await ref
                              .read(doctorServiceProvider)
                              .updateAppointmentStatus(
                                appointment.id,
                                'cancelled',
                              );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accentCoral,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: const Text('Cancel Booking'),
                      ),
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

  void _openFilterSheet() {
    var specialty = _selectedSpecialty;
    var gender = _selectedGender;
    var language = _selectedLanguage;
    var maxFee = _maxFee;
    var minRating = _minRating;
    var availableOnly = _onlyAvailableToday;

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
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: SingleChildScrollView(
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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Filter Doctors',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: AppColors.darkGreen,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                specialty = 'All';
                                gender = null;
                                language = null;
                                maxFee = null;
                                minRating = null;
                                availableOnly = false;
                              });
                            },
                            child: const Text('Reset'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _FilterGroup(
                        title: 'Specialty',
                        options: _specialties,
                        selected: specialty,
                        onSelect: (v) => setSheetState(() => specialty = v),
                      ),
                      _FilterGroup(
                        title: 'Gender',
                        options: const ['Any', 'Female', 'Male'],
                        selected: gender ?? 'Any',
                        onSelect: (v) =>
                            setSheetState(() => gender = v == 'Any' ? null : v),
                      ),
                      _FilterGroup(
                        title: 'Language',
                        options: const ['Any', 'Hindi', 'English'],
                        selected: language ?? 'Any',
                        onSelect: (v) => setSheetState(
                          () => language = v == 'Any' ? null : v,
                        ),
                      ),
                      _FilterGroup(
                        title: 'Max Fee',
                        options: const ['Any', '₹500', '₹800', '₹1200'],
                        selected: maxFee == null ? 'Any' : '₹$maxFee',
                        onSelect: (v) => setSheetState(() {
                          maxFee = v == 'Any'
                              ? null
                              : int.tryParse(v.replaceAll('₹', ''));
                        }),
                      ),
                      _FilterGroup(
                        title: 'Minimum Rating',
                        options: const ['Any', '4.0+', '4.5+'],
                        selected: minRating == null
                            ? 'Any'
                            : '${minRating!.toStringAsFixed(1)}+',
                        onSelect: (v) => setSheetState(() {
                          minRating = v == 'Any'
                              ? null
                              : double.tryParse(v.replaceAll('+', ''));
                        }),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.accentPink,
                        title: Text(
                          'Available slots listed',
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textDark,
                          ),
                        ),
                        value: availableOnly,
                        onChanged: (v) =>
                            setSheetState(() => availableOnly = v),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _selectedSpecialty = specialty;
                              _selectedGender = gender;
                              _selectedLanguage = language;
                              _maxFee = maxFee;
                              _minRating = minRating;
                              _onlyAvailableToday = availableOnly;
                            });
                            Navigator.of(ctx).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accentPink,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: Text(
                            'Apply Filters',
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

  void _showNotifications() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: AppColors.creamWhite,
        title: Text(
          'Notifications',
          style: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
          ),
        ),
        content: Text(
          'Your consultation reminders and doctor appointment updates will appear here.',
          style: GoogleFonts.inter(fontSize: 13, color: AppColors.textDark),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'OK',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: AppColors.accentPink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openProfile(Doctor doctor) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => DoctorProfileScreen(doctor: doctor),
      ),
    );
  }

  void _openBooking(Doctor doctor) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BookingScreen(doctor: doctor),
      ),
    );
  }
}

class _FilterGroup extends StatelessWidget {
  final String title;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelect;

  const _FilterGroup({
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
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
            children: options.map((opt) {
              final isSelected = opt == selected;
              return GestureDetector(
                onTap: () => onSelect(opt),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.accentPink
                        : AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    opt,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : AppColors.textDark,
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
