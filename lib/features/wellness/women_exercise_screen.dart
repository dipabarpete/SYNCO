import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../../models/cycle_data.dart';
import '../../providers/app_providers.dart';
import 'wellness_shared_widgets.dart';
import 'women_exercise_detail_screen.dart';
import 'women_exercise_model.dart';
import 'women_exercise_widgets.dart';

class WomenExerciseScreen extends ConsumerStatefulWidget {
  final WomenExerciseRepository? repository;

  const WomenExerciseScreen({super.key, this.repository});

  @override
  ConsumerState<WomenExerciseScreen> createState() =>
      _WomenExerciseScreenState();
}

class _WomenExerciseScreenState extends ConsumerState<WomenExerciseScreen> {
  late final WomenExerciseRepository _repository;
  WomenExerciseCatalog? _catalog;
  bool _isLoading = true;
  WomenExerciseCategory _selectedCategory = WomenExerciseCategory.all;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? WomenExerciseRepository();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    setState(() => _isLoading = true);
    final loaded = await _repository.loadCatalog();
    if (!mounted) return;
    setState(() {
      _catalog = loaded;
      _isLoading = false;
    });
  }

  void _openExerciseDetail(WomenExercise exercise, String heroTag) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WomenExerciseDetailScreen(
          exercise: exercise,
          heroTag: heroTag,
          decorationAssetPath: _catalog?.decorationAssetPath,
        ),
      ),
    );
  }

  List<WomenExercise> _filteredExercises(List<WomenExercise> all) {
    if (_selectedCategory == WomenExerciseCategory.all) return all;
    return all.where((e) => e.category == _selectedCategory).toList();
  }

  @override
  Widget build(BuildContext context) {
    final periodRecords = ref.watch(periodLogsProvider).records;
    final hasCyclePhase = periodRecords.isNotEmpty;
    final cycleData = hasCyclePhase ? ref.watch(cycleDataProvider) : null;

    final allExercises = (_catalog?.exercises ?? const <WomenExercise>[])
        .where((e) => e.hasLottie)
        .toList();
    final visibleCategories = WomenExerciseCategory.values.where((cat) {
      if (cat == WomenExerciseCategory.all) return true;
      return allExercises.any((e) => e.category == cat);
    }).toList();
    final filtered = _filteredExercises(allExercises);

    final phaseMatches = hasCyclePhase && cycleData != null
        ? allExercises
            .where((e) => e.matchesPhase(cycleData.currentPhase.name))
            .take(3)
            .toList()
        : const <WomenExercise>[];

    final bottomSafePadding = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.creamWhite,
        body: SyncoFloralBackground(
          showFlowers: false,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // 1. Clean 64 px Header
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: AppColors.creamWhite.withValues(alpha: 0.94),
                    border: Border(
                      bottom: BorderSide(
                        color: AppColors.borderGrey.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 20,
                          color: AppColors.textDark,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Move with your cycle',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Body
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.accentPink,
                          ),
                        )
                      : (_catalog?.hasLoadError ?? false)
                          ? _ErrorState(
                              decorationAssetPath:
                                  _catalog?.decorationAssetPath,
                              onRetry: _loadCatalog,
                            )
                          : CustomScrollView(
                              slivers: [
                                // Top Phase / Intro Card
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      16,
                                      16,
                                      8,
                                    ),
                                    child: _TopCycleCard(
                                      hasCyclePhase: hasCyclePhase,
                                      cycleData: cycleData,
                                      phaseMatches: phaseMatches,
                                      decorationAssetPath:
                                          _catalog?.decorationAssetPath,
                                      onTapExercise: (ex) =>
                                          _openExerciseDetail(
                                        ex,
                                        'phase_hero_${ex.id}',
                                      ),
                                    ),
                                  ),
                                ),

                                // Category Chips (40 px high, 16 px side padding)
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: SizedBox(
                                      height: 40,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        itemCount: visibleCategories.length,
                                        separatorBuilder: (_, _) =>
                                            const SizedBox(width: 8),
                                        itemBuilder: (context, index) {
                                          final cat = visibleCategories[index];
                                          final selected =
                                              cat == _selectedCategory;
                                          return GestureDetector(
                                            onTap: () => setState(
                                              () => _selectedCategory = cat,
                                            ),
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 180,
                                              ),
                                              curve: Curves.easeOut,
                                              height: 40,
                                              alignment: Alignment.center,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 16,
                                              ),
                                              decoration: BoxDecoration(
                                                color: selected
                                                    ? AppColors.accentPink
                                                    : AppColors.paleGreenCard,
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              child: Text(
                                                cat.label,
                                                maxLines: 1,
                                                softWrap: false,
                                                style: GoogleFonts.inter(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: selected
                                                      ? Colors.white
                                                      : AppColors.textDark,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                ),

                                // Empty filtered state or lazy Exercise List
                                if (filtered.isEmpty)
                                  SliverFillRemaining(
                                    hasScrollBody: false,
                                    child: _EmptyState(
                                      decorationAssetPath:
                                          _catalog?.decorationAssetPath,
                                      onShowAll: () => setState(
                                        () => _selectedCategory =
                                            WomenExerciseCategory.all,
                                      ),
                                    ),
                                  )
                                else
                                  SliverPadding(
                                    padding: EdgeInsets.fromLTRB(
                                      16,
                                      8,
                                      16,
                                      24 + bottomSafePadding,
                                    ),
                                    sliver: SliverList.builder(
                                      itemCount: filtered.length,
                                      itemBuilder: (context, index) {
                                        final ex = filtered[index];
                                        final heroTag =
                                            'exercise_hero_${ex.id}';
                                        return Padding(
                                          padding: EdgeInsets.only(
                                            bottom: index == filtered.length - 1
                                                ? 0
                                                : 12,
                                          ),
                                          child: _StaggeredReveal(
                                            index: index,
                                            child: ExerciseCard(
                                              exercise: ex,
                                              heroTag: heroTag,
                                              onStart: () =>
                                                  _openExerciseDetail(
                                                ex,
                                                heroTag,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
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
    );
  }
}

class _TopCycleCard extends StatefulWidget {
  final bool hasCyclePhase;
  final CycleData? cycleData;
  final List<WomenExercise> phaseMatches;
  final String? decorationAssetPath;
  final ValueChanged<WomenExercise> onTapExercise;

  const _TopCycleCard({
    required this.hasCyclePhase,
    required this.cycleData,
    required this.phaseMatches,
    required this.decorationAssetPath,
    required this.onTapExercise,
  });

  @override
  State<_TopCycleCard> createState() => _TopCycleCardState();
}

class _TopCycleCardState extends State<_TopCycleCard> {
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.88);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paleGreenCard,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: widget.hasCyclePhase &&
              widget.cycleData != null &&
              widget.phaseMatches.isNotEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Suggested for your phase',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.babyPink,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        widget.cycleData!.currentPhase.displayName,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 98,
                  child: PageView.builder(
                    controller: _pageController,
                    padEnds: false,
                    itemCount: widget.phaseMatches.length,
                    itemBuilder: (context, index) {
                      final item = widget.phaseMatches[index];
                      return Padding(
                        padding: EdgeInsets.only(
                          right: index == widget.phaseMatches.length - 1
                              ? 0
                              : 10,
                        ),
                        child: GestureDetector(
                          onTap: () => widget.onTapExercise(item),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.pureWhite.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                Hero(
                                  tag: 'phase_hero_${item.id}',
                                  child: WomenExerciseLottieBadge(
                                    assetPath: item.lottieAssetPath,
                                    size: 68,
                                    borderRadius: 16,
                                    playbackSpeed: item.playbackSpeed,
                                    isPlaying: true,
                                    showLeafPlaceholder: item.textOnly,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        item.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.playfairDisplay(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textDark,
                                          height: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${item.durationMinutes} min · ${item.level}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.darkGreen,
                                        ),
                                      ),
                                    ],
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
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gentle daily movement',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkGreen,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Calm, beginner-friendly stretches and walks to support your comfort and rhythm.',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          height: 1.45,
                          color: AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                WomenExerciseLottieBadge(
                  assetPath: widget.decorationAssetPath,
                  size: 84,
                  borderRadius: 22,
                  isPlaying: true,
                ),
              ],
            ),
    );
  }
}

class _StaggeredReveal extends StatefulWidget {
  final int index;
  final Widget child;

  const _StaggeredReveal({required this.index, required this.child});

  @override
  State<_StaggeredReveal> createState() => _StaggeredRevealState();
}

class _StaggeredRevealState extends State<_StaggeredReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    final delayMs = (widget.index.clamp(0, 5)) * 200;
    Future<void>.delayed(Duration(milliseconds: delayMs), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String? decorationAssetPath;
  final VoidCallback onShowAll;

  const _EmptyState({
    required this.decorationAssetPath,
    required this.onShowAll,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.paleGreenCard,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              WomenExerciseLottieBadge(
                assetPath: decorationAssetPath,
                size: 88,
                borderRadius: 22,
                isPlaying: true,
              ),
              const SizedBox(height: 14),
              Text(
                'No routines in this category yet',
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Try another category or view all gentle routines.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textMedium,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: onShowAll,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPink,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: const Text('Show all'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String? decorationAssetPath;
  final VoidCallback onRetry;

  const _ErrorState({
    required this.decorationAssetPath,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.paleGreenCard,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              WomenExerciseLottieBadge(
                assetPath: decorationAssetPath,
                size: 84,
                borderRadius: 22,
                showLeafPlaceholder: true,
              ),
              const SizedBox(height: 14),
              Text(
                'Could not load routines',
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Please try again in a moment.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textMedium,
                ),
              ),
              const SizedBox(height: 14),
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
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
