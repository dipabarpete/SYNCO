import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/synco_ui.dart';
import '../../../providers/app_providers.dart';
import '../models/doctor.dart';
import '../widgets/find_doctor_ui_widgets.dart';
import 'all_doctors_screen.dart';
import 'booking_screen.dart';
import 'doctor_profile_screen.dart';
import 'my_appointments_screen.dart';

/// Public hospitals stream (gracefully returns empty list on error/missing).
final hospitalsStreamProvider =
    StreamProvider<List<HospitalDirectoryItem>>((ref) {
  return FirebaseFirestore.instance
      .collection('hospitals')
      .snapshots()
      .map(
        (snap) => snap.docs
            .map((d) => HospitalDirectoryItem.fromMap(d.id, d.data()))
            .toList(),
      )
      .handleError((_) => const <HospitalDirectoryItem>[]);
});

class FindDoctorScreen extends ConsumerStatefulWidget {
  const FindDoctorScreen({super.key});

  @override
  ConsumerState<FindDoctorScreen> createState() => _FindDoctorScreenState();
}

class _FindDoctorScreenState extends ConsumerState<FindDoctorScreen> {
  final TextEditingController _searchController = TextEditingController();
  ConsultationMode? _selectedMode;
  String _query = '';
  String _selectedSpecialty = 'All';
  String? _selectedGender;
  String? _selectedLanguage;
  int? _maxFee;
  double? _minRating;
  bool _onlyAvailableToday = false;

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

  List<Doctor> _filter(List<Doctor> doctors) {
    final q = _query.trim().toLowerCase();
    return doctors.where((doctor) {
      if (_selectedMode != null) {
        if (_selectedMode == ConsultationMode.online &&
            doctor.mode != ConsultationMode.online &&
            !doctor.availabilitySlots.any(
              (s) => s['mode'] == 'online' || s['mode'] == 'both',
            )) {
          return false;
        }
        if (_selectedMode == ConsultationMode.offline &&
            !doctor.isOfflineConsultant) {
          return false;
        }
      }

      if (_selectedSpecialty != 'All') {
        final specTarget = _selectedSpecialty.toLowerCase();
        final matchesSpec =
            doctor.specialization.toLowerCase().contains(specTarget) ||
                doctor.specializations.any(
                  (s) => s.toLowerCase().contains(specTarget),
                );
        if (!matchesSpec) return false;
      }

      if (_selectedGender != null &&
          (doctor.gender ?? '').toLowerCase() !=
              _selectedGender!.toLowerCase()) {
        return false;
      }

      if (_selectedLanguage != null &&
          !doctor.languages.any(
            (l) => l.toLowerCase() == _selectedLanguage!.toLowerCase(),
          )) {
        return false;
      }

      if (_maxFee != null && doctor.consultationFee > _maxFee!) {
        return false;
      }

      if (_minRating != null && doctor.rating < _minRating!) {
        return false;
      }

      if (_onlyAvailableToday && doctor.availableDays.isEmpty) {
        return false;
      }

      if (q.isNotEmpty) {
        final matchesName = doctor.name.toLowerCase().contains(q);
        final matchesSpec = doctor.specialization.toLowerCase().contains(q) ||
            doctor.specializations.any((s) => s.toLowerCase().contains(q));
        final matchesClinic =
            (doctor.clinicName ?? '').toLowerCase().contains(q) ||
                (doctor.clinicLocation ?? '').toLowerCase().contains(q);
        if (!matchesName && !matchesSpec && !matchesClinic) return false;
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final doctorsAsync = ref.watch(doctorsProvider);
    final hospitalsAsync = ref.watch(hospitalsStreamProvider);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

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
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(bottom: 120 + bottomPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Header
                  FindDoctorAppHeader(
                    title: 'Find a Doctor',
                    onCalendarTap: _openAppointments,
                    onBellTap: _showNotifications,
                  ),

                  // 2. Search Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: FindDoctorSearchBar(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      onFilterTap: _openFilterSheet,
                      hasActiveFilters: _hasActiveFilters,
                    ),
                  ),

                  // 3. Specialty Chips
                  SpecialtyChips(
                    specialties: _specialties,
                    selected: _selectedSpecialty,
                    onSelected: (s) => setState(() => _selectedSpecialty = s),
                  ),
                  const SizedBox(height: 14),

                  // 4. Consultation Mode
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ConsultModeSelector(
                      selectedMode: _selectedMode,
                      onChanged: (m) => setState(() => _selectedMode = m),
                    ),
                  ),
                  const SizedBox(height: 22),

                  // 5. Doctor Sections + Hospitals
                  doctorsAsync.when(
                    data: (allDoctors) {
                      final filtered = _filter(allDoctors);
                      final suggested =
                          filtered.where((d) => d.rating >= 4.5).toList();
                      final nearby =
                          filtered.where((d) => d.isOfflineConsultant).toList();
                      final hospitals =
                          hospitalsAsync.valueOrNull ?? const [];

                      if (filtered.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: DoctorEmptyState(
                            onClearFilters: _clearAllFilters,
                          ),
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (suggested.isNotEmpty) ...[
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: FindDoctorSectionHeader(
                                title: 'Suggested Doctors',
                                onViewAll: () => _openAllDoctors(suggested),
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 204,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                itemCount: suggested.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 12),
                                itemBuilder: (context, index) {
                                  final doc = suggested[index];
                                  return FindDoctorCard(
                                    doctor: doc,
                                    width: 286,
                                    onTap: () => _openProfile(doc),
                                    onBook: () => _openBooking(doc),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 22),
                          ],

                          if (nearby.isNotEmpty) ...[
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: FindDoctorSectionHeader(
                                title: 'Nearby Doctors',
                                onViewAll: () => _openAllDoctors(nearby),
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 204,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                itemCount: nearby.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 12),
                                itemBuilder: (context, index) {
                                  final doc = nearby[index];
                                  return FindDoctorCard(
                                    doctor: doc,
                                    width: 286,
                                    onTap: () => _openProfile(doc),
                                    onBook: () => _openBooking(doc),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 22),
                          ],

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: FindDoctorSectionHeader(
                              title: 'All Available Doctors',
                              onViewAll: () => _openAllDoctors(filtered),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              children: filtered
                                  .map(
                                    (doc) => Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 12),
                                      child: FindDoctorCard(
                                        doctor: doc,
                                        onTap: () => _openProfile(doc),
                                        onBook: () => _openBooking(doc),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),

                          if (hospitals.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                'Partner Hospitals',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkGreen,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Column(
                                children: hospitals
                                    .map(
                                      (h) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 12),
                                        child: HospitalCard(hospital: h),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          DoctorSkeletonCard(),
                          DoctorSkeletonCard(),
                          DoctorSkeletonCard(),
                        ],
                      ),
                    ),
                    error: (_, _) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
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
                              'Could not load doctors',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.darkGreen,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Please check your connection and try again.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: AppColors.textMedium,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: () => ref.invalidate(doctorsProvider),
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

  void _openAppointments() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const MyAppointmentsScreen(),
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

  void _openAllDoctors(List<Doctor> doctors) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AllDoctorsScreen(doctors: doctors),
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
