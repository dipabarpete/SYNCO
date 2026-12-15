import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../../models/cycle_data.dart';
import '../../models/period_day_log.dart';
import '../../models/period_record.dart';
import '../../providers/app_providers.dart';
import 'services/cycle_calculation_service.dart';
import 'widgets/period_form_sheet.dart';

const Color _kPeriodFill = Color(0xFFF9C9D4);
const Color _kFertileFill = Color(0xFFFFF4CE);
const Color _kFertileBorder = Color(0xFFF0DF9C);
const Color _kOvulationFill = Color(0xFFFFB085);
const Color _kOvulationBorder = Color(0xFFF59E6B);

class MyCycleScreen extends ConsumerStatefulWidget {
  const MyCycleScreen({super.key});

  @override
  ConsumerState<MyCycleScreen> createState() => _MyCycleScreenState();
}

class _MyCycleScreenState extends ConsumerState<MyCycleScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  CyclePhase? _selectedPhaseTab;
  bool _showFullCalendar = false;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    // Deferred so `state` is not modified while the widget tree is building.
    Future.microtask(() => ref.read(periodLogsProvider.notifier).loadPeriods());
  }

  @override
  Widget build(BuildContext context) {
    final cycle = ref.watch(cycleDataProvider);
    final insights = ref.watch(cycleInsightsProvider);
    final periodLogs = ref.watch(periodLogsProvider);
    final activePhase = _selectedPhaseTab ??
        (insights.hasHistory ? insights.currentPhase : CyclePhase.menstrual);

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
              top: 64,
              right: -28,
              size: 84,
              opacity: 0.55,
            ),
            SyncoFlowerPlacement(
              assetPath: 'assets/flowers/Crayon-Textured Yellow Flower Sticker.png',
              bottom: -20,
              left: -22,
              size: 82,
              opacity: 0.55,
            ),
          ],
          child: SafeArea(
            child: Column(
              children: [
                // 1. Clean App Bar (back button, serif title, stats button)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      const SyncoBackButton(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'My Cycle & Fertility',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.playfairDisplay(
                            fontWeight: FontWeight.w700,
                            fontSize: 22,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: AppColors.pureWhite.withValues(alpha: 0.92),
                        shape: const CircleBorder(
                          side: BorderSide(color: AppColors.borderGrey),
                        ),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _showCycleReportModal(
                            context,
                            insights,
                            periodLogs,
                          ),
                          child: const SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(
                              Icons.analytics_outlined,
                              size: 20,
                              color: AppColors.darkGreen,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable Body
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      6,
                      16,
                      28 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 2. Month label + Week strip (+ expandable full calendar)
                        _buildWeekStripSection(insights, cycle),
                        const SizedBox(height: 16),

                        // 3. Large Hero Card (pink-to-peach gradient)
                        _buildHeroPredictionCard(insights, periodLogs),
                        const SizedBox(height: 16),

                        // Fertile Window & Ovulation Day Metric Cards
                        _buildHighlightsRow(insights),
                        const SizedBox(height: 16),

                        // 4. Row of 4 colored phase tabs + 5. Phase detail card
                        _buildPhaseTabsAndDetail(insights, activePhase),
                        const SizedBox(height: 16),

                        // 6. Cycle Insights (Estimated) card
                        _buildCycleInsightsCard(insights),
                        if (insights.hasHistory) const SizedBox(height: 16),

                        // Cycle Analysis entry card
                        _buildCycleAnalysisCard(insights, periodLogs),
                        const SizedBox(height: 20),

                        // 7. Period History
                        Text(
                          'Period History',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ..._buildPeriodHistorySection(periodLogs),
                        const SizedBox(height: 16),

                        // Add Period CTA
                        SyncoPillButton(
                          label: 'Add Period',
                          trailingIcon: Icons.event_note_rounded,
                          onPressed: _showAddPeriodSheet,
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

  // ── 2. Week Strip & Expandable Full Calendar ─────────────────────────────

  Widget _buildWeekStripSection(CycleInsights insights, CycleData cycle) {
    final anchor = _selectedDay ?? _focusedDay;
    final startDate = anchor.subtract(const Duration(days: 7));
    final days = List.generate(15, (i) => startDate.add(Duration(days: i)));
    final today = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: InkWell(
            onTap: () => setState(() => _showFullCalendar = !_showFullCalendar),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.pureWhite.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.borderGrey),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_month_outlined,
                    size: 15,
                    color: AppColors.darkGreen,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    DateFormat('MMMM yyyy').format(_focusedDay),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _showFullCalendar
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: AppColors.textMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 68,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final day = days[index];
              final isToday = isSameDay(today, day);
              final isSelected =
                  _selectedDay != null && isSameDay(_selectedDay!, day);
              final isPeriod =
                  insights.periodDays.any((d) => isSameDay(d, day));
              final isOvulation = insights.ovulationDay != null &&
                  isSameDay(insights.ovulationDay!, day);
              final isFertile =
                  insights.fertileDays.any((d) => isSameDay(d, day));

              final Color bgColor;
              final Color borderColor;
              final Color textColor;

              if (isToday) {
                bgColor = AppColors.accentPink;
                borderColor = AppColors.accentPink;
                textColor = Colors.white;
              } else if (isSelected) {
                bgColor = AppColors.babyPink;
                borderColor = AppColors.accentPink;
                textColor = AppColors.textDark;
              } else if (isPeriod) {
                bgColor = _kPeriodFill.withValues(alpha: 0.65);
                borderColor = AppColors.rosePink;
                textColor = AppColors.textDark;
              } else {
                bgColor = AppColors.pureWhite.withValues(alpha: 0.9);
                borderColor = AppColors.borderGrey;
                textColor = AppColors.textDark;
              }

              return GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedDay = day;
                    _focusedDay = day;
                  });
                  _openDayDetail(day);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 48,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: borderColor,
                      width: isSelected && !isToday ? 1.6 : 1.0,
                    ),
                    boxShadow: isToday || isSelected
                        ? const [
                            BoxShadow(
                              color: AppColors.shadowColor,
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        DateFormat('E').format(day).substring(0, 1),
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: isToday
                              ? Colors.white.withValues(alpha: 0.9)
                              : AppColors.textMedium,
                        ),
                      ),
                      Text(
                        '${day.day}',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isPeriod
                              ? (isToday ? Colors.white : AppColors.accentCoral)
                              : isOvulation
                                  ? AppColors.accentOrange
                                  : isFertile
                                      ? AppColors.accentOlive
                                      : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 240),
          crossFadeState: _showFullCalendar
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          firstChild: const SizedBox.shrink(),
          secondChild: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _buildCalendarCard(insights, cycle),
          ),
        ),
      ],
    );
  }

  // ── 3. Large Hero Card (soft pink-to-peach gradient) ─────────────────────

  Widget _buildHeroPredictionCard(
    CycleInsights insights,
    PeriodLogsState periodLogs,
  ) {
    final days = insights.daysUntilNextPeriod;
    final hasPrediction =
        insights.hasHistory && insights.predictedNextPeriod != null;

    final String headlineTop;
    final String headlineMain;
    if (!insights.hasHistory) {
      headlineTop = 'Cycle tracking';
      headlineMain = 'Log your period to see predictions';
    } else if (!hasPrediction || days == null) {
      headlineTop = 'Cycle tracking';
      headlineMain = 'Log more periods for prediction';
    } else if (days < 0) {
      final overdue = -days;
      headlineTop = 'Period predicted';
      headlineMain = '$overdue day${overdue == 1 ? '' : 's'} ago';
    } else if (days == 0) {
      headlineTop = 'Period starts';
      headlineMain = 'Today';
    } else {
      headlineTop = 'Period starts in';
      headlineMain = '$days day${days == 1 ? '' : 's'}';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFDE4EE), Color(0xFFFFEAD8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: AppColors.blushPinkLight.withValues(alpha: 0.75),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headlineTop,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMedium,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      headlineMain,
                      style: GoogleFonts.playfairDisplay(
                        fontSize: hasPrediction ? 30 : 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  onTap: () =>
                      _showCycleReportModal(context, insights, periodLogs),
                  borderRadius: BorderRadius.circular(999),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'My analysis',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: AppColors.textDark,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.pureWhite.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _phaseIcon(
                    insights.hasHistory
                        ? insights.currentPhase
                        : CyclePhase.menstrual,
                  ),
                  size: 15,
                  color: AppColors.accentPink,
                ),
                const SizedBox(width: 6),
                Text(
                  insights.hasHistory
                      ? '${insights.currentPhase.displayName} (Estimated)'
                      : 'No cycle logged yet',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── 4 & 5. 4 Phase Square Tabs + Phase Detail Card ───────────────────────

  Color _phaseColor(CyclePhase phase) {
    switch (phase) {
      case CyclePhase.menstrual:
        return AppColors.accentCoral;
      case CyclePhase.follicular:
        return AppColors.accentPink;
      case CyclePhase.ovulation:
        return AppColors.accentOrange;
      case CyclePhase.luteal:
        return AppColors.accentOlive;
    }
  }

  IconData _phaseIcon(CyclePhase phase) {
    switch (phase) {
      case CyclePhase.menstrual:
        return Icons.water_drop_rounded;
      case CyclePhase.follicular:
        return Icons.local_florist_rounded;
      case CyclePhase.ovulation:
        return Icons.wb_sunny_rounded;
      case CyclePhase.luteal:
        return Icons.bedtime_rounded;
    }
  }

  List<String> _phaseSymptoms(CyclePhase phase) {
    switch (phase) {
      case CyclePhase.menstrual:
        return const ['Cramps', 'Fatigue', 'Lower back ache', 'Rest needed'];
      case CyclePhase.follicular:
        return const ['Rising energy', 'Clear focus', 'Light mood'];
      case CyclePhase.ovulation:
        return const ['Peak fertility', 'Vibrant energy', 'Glowing skin'];
      case CyclePhase.luteal:
        return const ['Bloating', 'Fatigue', 'Cravings', 'Mood shifts'];
    }
  }

  Widget _buildPhaseTabsAndDetail(
    CycleInsights insights,
    CyclePhase activePhase,
  ) {
    final activeColor = _phaseColor(activePhase);
    final paleBg = Color.lerp(AppColors.pureWhite, activeColor, 0.14)!;
    final hasKnownLength =
        insights.hasHistory && insights.averageCycleLength > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: CyclePhase.values.map((phase) {
            final isSelected = phase == activePhase;
            final color = _phaseColor(phase);
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _selectedPhaseTab = phase),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        height: isSelected ? 64 : 56,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(20),
                          border: isSelected
                              ? Border.all(
                                  color: AppColors.textDark.withValues(alpha: 0.25),
                                  width: 1.5,
                                )
                              : null,
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.35),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Center(
                          child: Icon(
                            _phaseIcon(phase),
                            color: Colors.white,
                            size: isSelected ? 24 : 20,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 10,
                      child: isSelected
                          ? CustomPaint(
                              size: const Size(16, 10),
                              painter: _TabPointerPainter(color: paleBg),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: paleBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: activeColor.withValues(alpha: 0.32),
            ),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadowColor,
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Column(
              key: ValueKey(activePhase),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activePhase.displayName,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  hasKnownLength && insights.currentDayOfCycle > 0
                      ? 'Day ${insights.currentDayOfCycle} of ${insights.averageCycleLength}'
                      : 'Log your period to see cycle days',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMedium,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _phaseDescription(activePhase),
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Typical symptoms',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMedium,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _phaseSymptoms(activePhase).map((symptom) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: activeColor.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        symptom,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Calendar ──────────────────────────────────────────────────────────────

  Widget _buildCalendarCard(CycleInsights insights, CycleData cycle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.borderGrey.withValues(alpha: 0.4)),
          ),
          child: TableCalendar(
            firstDay: DateTime.utc(2025, 1, 1),
            lastDay: DateTime.utc(2027, 12, 31),
            focusedDay: _focusedDay,
            calendarFormat: _calendarFormat,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            onDaySelected: (selectedDay, focusedDay) {
              setState(() {
                _selectedDay = selectedDay;
                _focusedDay = focusedDay;
              });
              _openDayDetail(selectedDay);
            },
            onFormatChanged: (format) {
              setState(() {
                _calendarFormat = format;
              });
            },
            calendarBuilders: CalendarBuilders(
              prioritizedBuilder: (context, day, focusedDay) =>
                  _buildDayCell(day, focusedDay, insights),
            ),
            calendarStyle: CalendarStyle(
              todayDecoration: const BoxDecoration(
                color: AppColors.softLavender,
                shape: BoxShape.circle,
              ),
              selectedDecoration: const BoxDecoration(
                color: AppColors.softPurple,
                shape: BoxShape.circle,
              ),
            ),
            headerStyle: HeaderStyle(
              titleCentered: true,
              formatButtonDecoration: BoxDecoration(
                color: AppColors.babyPink,
                borderRadius: BorderRadius.circular(16),
              ),
              formatButtonTextStyle: GoogleFonts.inter(
                color: AppColors.softPurple,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _legendItem(AppColors.rosePink, 'Period'),
            const SizedBox(width: 14),
            _legendItem(_kOvulationFill, 'Ovulation (est.)'),
            const SizedBox(width: 14),
            _legendItem(_kFertileBorder, 'Fertility window (est.)'),
          ],
        ),
      ],
    );
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 10.5, color: AppColors.textMedium),
        ),
      ],
    );
  }

  Widget _buildDayCell(DateTime day, DateTime focusedDay, CycleInsights insights) {
    final isSelected = _selectedDay != null && isSameDay(_selectedDay, day);
    final isToday = isSameDay(DateTime.now(), day);
    final inMonth = day.year == focusedDay.year && day.month == focusedDay.month;
    final isPeriodDay = insights.periodDays.contains(day);
    final isFertileDay = insights.fertileDays.contains(day);
    final isOvulationDay = insights.ovulationDay != null &&
        isSameDay(insights.ovulationDay!, day);

    Color? bg;
    Color textColor = inMonth ? AppColors.textDark : AppColors.textLight;
    Color? border;
    bool boldText = false;

    if (isSelected) {
      bg = AppColors.softPurple;
      textColor = Colors.white;
      boldText = true;
    } else if (isToday) {
      bg = AppColors.softLavender;
      textColor = AppColors.softPurple;
      boldText = true;
    } else if (isPeriodDay) {
      bg = _kPeriodFill;
      textColor = AppColors.deepRose;
      border = AppColors.rosePink;
      boldText = true;
    } else if (isOvulationDay) {
      bg = _kOvulationFill;
      textColor = Colors.white;
      border = _kOvulationBorder;
      boldText = true;
    } else if (isFertileDay) {
      bg = _kFertileFill;
      textColor = AppColors.textDark;
      border = _kFertileBorder;
    }

    final showMarkerDots = isSelected || isToday;
    final dots = <Widget>[
      if (showMarkerDots && isPeriodDay)
        _dot(AppColors.rosePink),
      if (showMarkerDots && isFertileDay)
        _dot(_kFertileBorder),
      if (showMarkerDots && isOvulationDay)
        _dot(_kOvulationFill),
    ];

    return Container(
      margin: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: border != null ? Border.all(color: border, width: 1.4) : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(),
          Text(
            '${day.day}',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: boldText ? FontWeight.bold : FontWeight.w500,
              color: textColor,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: dots.isEmpty ? const [SizedBox(height: 5)] : dots,
          ),
          const SizedBox(height: 2),
        ],
      ),
    );
  }

  Widget _dot(Color color) {
    return Container(
      width: 4.5,
      height: 4.5,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  // ── Highlights ────────────────────────────────────────────────────────────

  Widget _buildHighlightsRow(CycleInsights insights) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final start = insights.fertileWindowStart;
    final end = insights.fertileWindowEnd;
    final hasFertile = insights.hasHistory && start != null && end != null;

    final String fertileDateText;
    final String fertileSubText;
    final String fertileStatus;
    if (!hasFertile) {
      fertileDateText = '--';
      fertileSubText = 'Log your period to see this';
      fertileStatus = 'No data';
    } else {
      final startDay = DateTime(start.year, start.month, start.day);
      final endDay = DateTime(end.year, end.month, end.day);
      fertileDateText =
          '${DateFormat('MMM d').format(startDay)} - ${DateFormat('MMM d').format(endDay)}';
      if (!today.isBefore(startDay) && !today.isAfter(endDay)) {
        fertileSubText = 'Ongoing';
        fertileStatus = 'Ongoing';
      } else if (today.isBefore(startDay)) {
        final diff = startDay.difference(today).inDays;
        fertileSubText = 'In $diff day${diff == 1 ? '' : 's'}';
        fertileStatus = 'Upcoming';
      } else {
        fertileSubText = 'Passed';
        fertileStatus = 'Passed';
      }
    }

    final ov = insights.estimatedOvulation;
    final hasOv = insights.hasHistory && ov != null;
    final String ovDateText;
    final String ovSubText;
    final String ovStatus;
    if (!hasOv) {
      ovDateText = '--';
      ovSubText = 'Log your period to see this';
      ovStatus = 'No data';
    } else {
      final ovDay = DateTime(ov.year, ov.month, ov.day);
      ovDateText = DateFormat('MMM d').format(ovDay);
      final diff = ovDay.difference(today).inDays;
      if (diff == 0) {
        ovSubText = 'Today';
        ovStatus = 'Today';
      } else if (diff > 0) {
        ovSubText = 'In $diff day${diff == 1 ? '' : 's'}';
        ovStatus = 'Upcoming';
      } else {
        ovSubText = 'Passed';
        ovStatus = 'Passed';
      }
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _buildMetricCard(
              icon: Icons.favorite_rounded,
              title: 'Fertile Window',
              primaryValue: fertileDateText,
              relativeText: fertileSubText,
              statusLabel: fertileStatus,
              bgColor: AppColors.babyPink,
              iconColor: AppColors.accentPink,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildMetricCard(
              icon: Icons.wb_sunny_rounded,
              title: 'Ovulation Day',
              primaryValue: ovDateText,
              relativeText: ovSubText,
              statusLabel: ovStatus,
              bgColor: const Color(0xFFFFF1E4),
              iconColor: AppColors.accentOrange,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required IconData icon,
    required String title,
    required String primaryValue,
    required String relativeText,
    required String statusLabel,
    required Color bgColor,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: iconColor.withValues(alpha: 0.28)),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(
                  color: AppColors.pureWhite,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 16),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            primaryValue,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            relativeText,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textMedium,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.pureWhite.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              statusLabel,
              style: GoogleFonts.inter(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCycleAnalysisCard(
    CycleInsights insights,
    PeriodLogsState periodLogs,
  ) {
    final loggedCount = periodLogs.records.length;
    final isReady = loggedCount >= 2;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.pureWhite.withValues(alpha: 0.96),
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
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: () => _showCycleReportModal(context, insights, periodLogs),
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: AppColors.babyPink,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.bar_chart_rounded,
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
                        'Cycle Analysis',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkGreen,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isReady
                            ? 'View your cycle trends, variation & full report'
                            : 'Log 2 cycles to unlock your report ($loggedCount/2 logged)',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── 6. Cycle Insights (Estimated) ─────────────────────────────────────────

  Widget _buildCycleInsightsCard(CycleInsights insights) {
    if (!insights.hasHistory) return const SizedBox.shrink();
    final next = insights.predictedNextPeriod;
    final ovulation = insights.estimatedOvulation;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: const BoxDecoration(
                  color: AppColors.babyPink,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  size: 16,
                  color: AppColors.accentPink,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Cycle Insights (Estimated)',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _insightRow(
            Icons.calendar_today_outlined,
            AppColors.accentPink,
            'Next expected period',
            next != null ? DateFormat('d MMM yyyy').format(next) : '--',
          ),
          _insightRow(
            Icons.favorite_border_rounded,
            AppColors.accentCoral,
            'Estimated fertile window',
            insights.fertileWindowStart != null
                ? '${DateFormat('d MMM').format(insights.fertileWindowStart!)} – '
                    '${DateFormat('d MMM').format(insights.fertileWindowEnd!)}'
                : '--',
          ),
          _insightRow(
            Icons.wb_sunny_outlined,
            AppColors.accentOrange,
            'Estimated ovulation day',
            ovulation != null
                ? DateFormat('d MMM yyyy').format(ovulation)
                : '--',
          ),
          _insightRow(
            Icons.loop_rounded,
            AppColors.darkGreen,
            'Average cycle length',
            insights.averageCycleLength > 0
                ? '${insights.averageCycleLength} days'
                : '--',
          ),
          _insightRow(
            Icons.timelapse_rounded,
            AppColors.accentOlive,
            'Average period length',
            insights.averagePeriodDuration > 0
                ? '${insights.averagePeriodDuration} days'
                : '--',
          ),
          if (insights.cycleNumber > 0)
            _insightRow(
              Icons.repeat_rounded,
              AppColors.accentPink,
              'Current cycle #',
              '${insights.cycleNumber}',
            ),
          if (insights.predictedPeriodStarts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Predicted upcoming periods:',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 4),
            for (final date in insights.predictedPeriodStarts)
              Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 2),
                child: Text(
                  '• ${DateFormat('d MMM yyyy').format(date)}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textMedium,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.pureWhite.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'All dates shown here are estimates based on your logged cycle '
              'history. They are predictions, not exact biological dates or '
              'medical advice.',
              style: GoogleFonts.inter(
                fontSize: 10.5,
                color: AppColors.textMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _insightRow(
    IconData icon,
    Color iconColor,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppColors.textMedium,
              ),
            ),
          ),
          Text(
            value,
            textAlign: TextAlign.end,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }

  // ── Period History ────────────────────────────────────────────────────────

  List<Widget> _buildPeriodHistorySection(PeriodLogsState logs) {
    if (logs.isLoading && logs.records.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 36),
          child: Center(
            child: CircularProgressIndicator(color: AppColors.softPurple),
          ),
        ),
      ];
    }

    final errorMessage = logs.errorMessage;
    if (errorMessage != null) {
      return [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.babyPink.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.rosePink.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.cloud_off_rounded,
                      color: AppColors.rosePink, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      errorMessage,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () =>
                    ref.read(periodLogsProvider.notifier).loadPeriods(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.softPurple,
                ),
              ),
            ],
          ),
        ),
      ];
    }

    if (logs.records.isEmpty) {
      return [_buildEmptyPeriodState()];
    }

    final sorted = [...logs.records]
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
    return sorted.asMap().entries.map((entry) {
      final cycleNumber = sorted.length - entry.key;
      return _buildPeriodRecordCard(entry.value, cycleNumber: cycleNumber);
    }).toList();
  }

  Widget _buildEmptyPeriodState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.paleGreenCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.borderGrey),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.water_drop_outlined,
            color: AppColors.accentPink,
            size: 40,
          ),
          const SizedBox(height: 10),
          Text(
            'Start tracking your period',
            style: GoogleFonts.playfairDisplay(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap "Add Period" below to log and save your first period.',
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

  Widget _buildPeriodRecordCard(PeriodRecord record, {required int cycleNumber}) {
    final end = record.endDate;
    final dayCount = end == null
        ? 1
        : end.difference(record.startDate).inDays + 1;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.borderGrey),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => _openPeriodDetail(record),
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cycle #$cycleNumber',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textLight,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Text(
                        _formatPeriodRange(record),
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppColors.textDark,
                        ),
                      ),
                      Text(
                        '$dayCount day${dayCount == 1 ? '' : 's'} • Tap for daily logs',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.textMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                if (record.flowLevelDisplay != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.softLavender,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      record.flowLevelDisplay!,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.softPurple,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final mood in record.moods)
                  _miniChip('😊 $mood', AppColors.softLavender, AppColors.softPurple),
                for (final symptom in record.symptoms)
                  _miniChip('🩺 $symptom', AppColors.babyPink, AppColors.deepRose),
                if (record.discharge != null)
                  _miniChip('💧 ${record.discharge}', AppColors.skyBlue, AppColors.softPurple),
                for (final item in record.digestion)
                  _miniChip('🫄 $item', AppColors.mintGreen, AppColors.confirmedGreen),
                for (final item in record.otherFactors)
                  _miniChip('🌿 $item', AppColors.pendingAmberSoft, AppColors.pendingAmber),
              ],
            ),
            if (record.moods.isEmpty &&
                record.symptoms.isEmpty &&
                record.discharge == null &&
                record.digestion.isEmpty &&
                record.otherFactors.isEmpty)
              Text(
                'No additional health logs for this period.',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.textLight,
                ),
              ),
            if (record.painLevel != null && record.painLevel! > 0)
              Text(
                'Pain: ${record.painLevel}/5',
                style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMedium),
              ),
            if (record.notes != null && record.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                record.notes!,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontStyle: FontStyle.italic,
                  color: AppColors.textMedium,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _editPeriod(record),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.softPurple,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                const SizedBox(width: 4),
                TextButton.icon(
                  onPressed: () => _confirmDeletePeriod(record),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: const Text('Delete'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.deepRose,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatPeriodRange(PeriodRecord record) {
    final start = DateFormat('dd MMM yyyy').format(record.startDate);
    final end = record.endDate;
    if (end == null || isSameDay(record.startDate, end)) {
      return start;
    }
    return '$start – ${DateFormat('dd MMM yyyy').format(end)}';
  }

  Widget _miniChip(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(fontSize: 10.5, color: fg, fontWeight: FontWeight.w600),
      ),
    );
  }

  // ── Detail sheets ─────────────────────────────────────────────────────────

  void _openPeriodDetail(PeriodRecord record) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _PeriodDetailSheet(record: record),
    );
  }

  void _openDayDetail(DateTime day) {
    final records = ref.read(periodLogsProvider).records;
    PeriodRecord? owner;
    for (final record in records) {
      if (record.periodDates.any((d) => isSameDay(d, day))) {
        owner = record;
        break;
      }
    }
    if (owner == null) return;
    final selectedRecord = owner;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _DayDetailSheet(record: selectedRecord, day: day),
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _showAddPeriodSheet() async {
    final saved = await PeriodFormSheet.show(context);
    if (!mounted || saved != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Period saved successfully!')),
    );
  }

  Future<void> _editPeriod(PeriodRecord record) async {
    final saved = await PeriodFormSheet.show(context, record: record);
    if (!mounted || saved != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Period updated — predictions recalculated!')),
    );
  }

  Future<void> _confirmDeletePeriod(PeriodRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Delete this period?'),
        content: Text(
          'This will permanently remove your period starting '
          '${DateFormat('dd MMM yyyy').format(record.startDate)} '
          'and its daily logs.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.deepRose,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final error =
        await ref.read(periodLogsProvider.notifier).deletePeriod(record.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? 'Period deleted successfully!',
        ),
      ),
    );
  }

  void _showCycleReportModal(
    BuildContext context,
    CycleInsights insights,
    PeriodLogsState periodLogs,
  ) {
    final sorted = [...periodLogs.records]
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    final observedCycles = <({String label, int days})>[];
    for (int i = 1; i < sorted.length; i++) {
      final days = sorted[i].startDate.difference(sorted[i - 1].startDate).inDays;
      if (days > 0) {
        observedCycles.add((
          label: DateFormat('MMM').format(sorted[i - 1].startDate),
          days: days,
        ));
      }
    }
    final lastSix = observedCycles.length > 6
        ? observedCycles.sublist(observedCycles.length - 6)
        : observedCycles;

    int? variationDays;
    if (observedCycles.length >= 2) {
      final minDays =
          observedCycles.map((e) => e.days).reduce((a, b) => a < b ? a : b);
      final maxDays =
          observedCycles.map((e) => e.days).reduce((a, b) => a > b ? a : b);
      variationDays = maxDays - minDays;
    }

    final next = insights.predictedNextPeriod;
    final ovulation = insights.estimatedOvulation;
    final fertileStr = insights.fertileWindowStart != null &&
            insights.fertileWindowEnd != null
        ? '${DateFormat('d MMM').format(insights.fertileWindowStart!)} - ${DateFormat('d MMM').format(insights.fertileWindowEnd!)}'
        : '--';

    final String summaryText;
    if (sorted.length < 2) {
      summaryText = 'Log 2 cycles to unlock your report.';
    } else {
      final avgStr = insights.averageCycleLength > 0
          ? '${insights.averageCycleLength}-day average cycle'
          : 'logged cycle history';
      final regStr = insights.isRegular ? 'regular' : 'irregular';
      final varStr = variationDays != null
          ? ' with a $variationDays-day variation'
          : '';
      summaryText =
          'Based on ${sorted.length} logged cycles, your pattern appears $regStr ($avgStr$varStr). '
          'You are currently in ${insights.currentPhase.displayName}'
          '${insights.currentDayOfCycle > 0 ? ' (Day ${insights.currentDayOfCycle})' : ''}.';
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.88,
        ),
        decoration: const BoxDecoration(
          color: AppColors.creamWhite,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderGrey,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      Icons.analytics_outlined,
                      color: AppColors.accentPink,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Cycle Analysis Report',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkGreen,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.textDark,
                      ),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (sorted.length < 2)
                  Container(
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
                          Icons.bar_chart_rounded,
                          size: 36,
                          color: AppColors.darkGreen,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Log 2 cycles to unlock your report',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Once at least 2 period starts are logged, your cycle length chart, variation, and full summary will appear here.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: AppColors.textMedium,
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  // Summary box
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.babyPink,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: AppColors.accentPink.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      summaryText,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        height: 1.45,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Key metrics 2x2
                  Row(
                    children: [
                      Expanded(
                        child: _ReportMetricBox(
                          label: 'Avg Cycle Length',
                          value: insights.averageCycleLength > 0
                              ? '${insights.averageCycleLength} days'
                              : '--',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ReportMetricBox(
                          label: 'Avg Period Length',
                          value: insights.averagePeriodDuration > 0
                              ? '${insights.averagePeriodDuration} days'
                              : '--',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ReportMetricBox(
                          label: 'Regularity',
                          value: insights.isRegular ? 'Regular' : 'Irregular',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ReportMetricBox(
                          label: 'Variation',
                          value: variationDays != null
                              ? '$variationDays days'
                              : '--',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Last 6 cycle lengths chart
                  if (lastSix.isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.borderGrey),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Last ${lastSix.length} Cycle Lengths (days)',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 14),
                          _CycleLengthBarChart(entries: lastSix),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Phase & estimates
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.paleGreenCard,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.borderGrey),
                    ),
                    child: Column(
                      children: [
                        _insightRow(
                          Icons.spa_outlined,
                          AppColors.darkGreen,
                          'Current phase & day',
                          insights.currentDayOfCycle > 0
                              ? '${insights.currentPhase.displayName} (Day ${insights.currentDayOfCycle})'
                              : insights.currentPhase.displayName,
                        ),
                        _insightRow(
                          Icons.calendar_today_outlined,
                          AppColors.accentPink,
                          'Next period (est.)',
                          next != null
                              ? DateFormat('d MMM yyyy').format(next)
                              : '--',
                        ),
                        _insightRow(
                          Icons.favorite_border_rounded,
                          AppColors.accentCoral,
                          'Fertile window (est.)',
                          fertileStr,
                        ),
                        _insightRow(
                          Icons.wb_sunny_outlined,
                          AppColors.accentOrange,
                          'Ovulation (est.)',
                          ovulation != null
                              ? DateFormat('d MMM yyyy').format(ovulation)
                              : '--',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderGrey),
                  ),
                  child: Text(
                    'Estimates only, not for contraception or diagnosis.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMedium,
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

  String _phaseDescription(CyclePhase phase) => phase.description;
}

// ── Period Detail Sheet ─────────────────────────────────────────────────────

class _PeriodDetailSheet extends StatelessWidget {
  final PeriodRecord record;

  const _PeriodDetailSheet({required this.record});

  @override
  Widget build(BuildContext context) {
    final dayLogs = record.periodDates
        .map((date) => record.logForDate(date))
        .whereType<PeriodDayLog>()
        .toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.lightGrey,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text('🩸', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Period — ${DateFormat('dd MMM yyyy').format(record.startDate)}'
                    '${record.endDate != null ? ' – ${DateFormat('dd MMM yyyy').format(record.endDate!)}' : ''}',
                    style: GoogleFonts.outfit(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (record.flowLevelDisplay != null) ...[
              _label('Flow', record.flowLevelDisplay!),
              const SizedBox(height: 6),
            ],
            if (record.painLevel != null && record.painLevel! > 0) ...[
              _label('Pain', '${record.painLevel}/5'),
              const SizedBox(height: 6),
            ],
            if (record.moods.isNotEmpty) ...[
              _label('Moods', record.moods.join(', ')),
              const SizedBox(height: 6),
            ],
            if (record.symptoms.isNotEmpty) ...[
              _label('Symptoms', record.symptoms.join(', ')),
              const SizedBox(height: 6),
            ],
            if (record.discharge != null) ...[
              _label('Discharge', record.discharge!),
              const SizedBox(height: 6),
            ],
            if (record.digestion.isNotEmpty) ...[
              _label('Digestion & Stool', record.digestion.join(', ')),
              const SizedBox(height: 6),
            ],
            if (record.otherFactors.isNotEmpty) ...[
              _label('Other', record.otherFactors.join(', ')),
              const SizedBox(height: 6),
            ],
            if (record.notes != null && record.notes!.trim().isNotEmpty) ...[
              _label('Notes', record.notes!),
              const SizedBox(height: 6),
            ],
            if (record.moods.isEmpty &&
                record.symptoms.isEmpty &&
                record.discharge == null &&
                record.digestion.isEmpty &&
                record.otherFactors.isEmpty)
              Text(
                'No additional health logs recorded for this period.',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: AppColors.textLight,
                ),
              ),
            if (dayLogs.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'Daily Logs',
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              for (final dayLog in dayLogs) _buildDayLogTile(dayLog),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDayLogTile(PeriodDayLog log) {
    final parts = <String>[
      if (log.flowLevel != null) log.flowLevel!,
      ...log.moods,
      ...log.symptoms,
      if (log.discharge != null) '💧 ${log.discharge}',
      ...log.digestion,
      ...log.otherFactors,
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.babyPink,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '🩸 ${DateFormat('d MMM').format(log.date)}',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: AppColors.deepRose,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              parts.isEmpty ? 'No extra logs' : parts.join(' • '),
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textMedium,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: AppColors.textDark,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Day Detail Sheet ────────────────────────────────────────────────────────

class _DayDetailSheet extends StatelessWidget {
  final PeriodRecord record;
  final DateTime day;

  const _DayDetailSheet({required this.record, required this.day});

  @override
  Widget build(BuildContext context) {
    final log = record.logForDate(day);
    final flow = log?.flowLevel ?? record.flowLevel;
    final pain = log?.painLevel ?? record.painLevel;
    final moods = log?.moods.isNotEmpty == true ? log!.moods : record.moods;
    final symptoms =
        log?.symptoms.isNotEmpty == true ? log!.symptoms : record.symptoms;
    final discharge = log?.discharge ?? record.discharge;
    final digestion =
        log?.digestion.isNotEmpty == true ? log!.digestion : record.digestion;
    final others =
        log?.otherFactors.isNotEmpty == true ? log!.otherFactors : record.otherFactors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🩸', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Text(
                DateFormat('EEEE, d MMM yyyy').format(day),
                style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Saved with the period entry starting '
            '${DateFormat('dd MMM yyyy').format(record.startDate)}',
            style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMedium),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _chip('🩸 Period', AppColors.rosePink, Colors.white),
              if (flow != null)
                _chip('💧 Flow: $flow', AppColors.softLavender, AppColors.softPurple),
              if (pain != null && pain > 0)
                _chip('🤕 Pain: $pain/5', AppColors.babyPink, AppColors.deepRose),
              for (final mood in moods)
                _chip('😊 $mood', AppColors.softLavender, AppColors.softPurple),
              for (final symptom in symptoms)
                _chip('🩺 $symptom', AppColors.babyPink, AppColors.deepRose),
              if (discharge != null)
                _chip('💧 $discharge', AppColors.skyBlue, AppColors.softPurple),
              for (final item in digestion)
                _chip('🫄 $item', AppColors.mintGreen, AppColors.confirmedGreen),
              for (final item in others)
                _chip('🌿 $item', AppColors.pendingAmberSoft, AppColors.pendingAmber),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class _TabPointerPainter extends CustomPainter {
  final Color color;

  const _TabPointerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(0, size.height)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TabPointerPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ReportMetricBox extends StatelessWidget {
  final String label;
  final String value;

  const _ReportMetricBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              color: AppColors.textMedium,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _CycleLengthBarChart extends StatelessWidget {
  final List<({String label, int days})> entries;

  const _CycleLengthBarChart({required this.entries});

  @override
  Widget build(BuildContext context) {
    final maxDays =
        entries.map((e) => e.days).reduce((a, b) => a > b ? a : b).clamp(1, 90);

    return SizedBox(
      height: 130,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: entries.map((entry) {
          final ratio = (entry.days / maxDays).clamp(0.15, 1.0);
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '${entry.days}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: ratio,
                        child: Container(
                          width: 24,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                AppColors.blushPinkLight,
                                AppColors.accentPink,
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    entry.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppColors.textMedium,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
