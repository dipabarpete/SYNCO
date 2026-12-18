import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';

typedef SaveMissingCycleCallback = Future<void> Function({
  required DateTime lastPeriodStart,
  required int periodDurationDays,
  int? usualCycleLength,
  required bool isRegular,
});

class PeriodCycleOverviewCard extends StatefulWidget {
  final bool hasHistory;
  final bool isCycleLengthKnown;
  final bool isRegular;
  final bool isOverdue;
  final int overdueDays;
  final DateTime? predictedNextPeriod;
  final DateTime? estimatedRangeStart;
  final DateTime? estimatedRangeEnd;
  final String currentPhase;
  final int currentDay;
  final int totalDays;
  final int daysUntilNextPeriod;
  final String fertilityWindow;
  final int daysUntilOvulation;
  final VoidCallback? onTap;
  final SaveMissingCycleCallback? onSaveCycleInfo;

  const PeriodCycleOverviewCard({
    super.key,
    this.hasHistory = false,
    this.isCycleLengthKnown = false,
    this.isRegular = true,
    this.isOverdue = false,
    this.overdueDays = 0,
    this.predictedNextPeriod,
    this.estimatedRangeStart,
    this.estimatedRangeEnd,
    this.currentPhase = '',
    this.currentDay = 0,
    this.totalDays = 0,
    this.daysUntilNextPeriod = 0,
    this.fertilityWindow = '',
    this.daysUntilOvulation = 0,
    this.onTap,
    this.onSaveCycleInfo,
  });

  @override
  State<PeriodCycleOverviewCard> createState() =>
      _PeriodCycleOverviewCardState();
}

class _PeriodCycleOverviewCardState extends State<PeriodCycleOverviewCard> {
  DateTime? _lastPeriodStart;
  int _durationDays = 5;
  bool _cycleLengthNotSure = false;
  bool _isRegular = true;
  bool _isSaving = false;
  final TextEditingController _cycleLengthController =
      TextEditingController(text: '28');

  @override
  void dispose() {
    _cycleLengthController.dispose();
    super.dispose();
  }

  int? get _parsedCycleLength {
    if (_cycleLengthNotSure) return null;
    final parsed = int.tryParse(_cycleLengthController.text.trim());
    if (parsed == null || parsed < 15 || parsed > 90) return null;
    return parsed;
  }

  bool get _canSave {
    if (_isSaving || _lastPeriodStart == null) return false;
    if (!_cycleLengthNotSure && _parsedCycleLength == null) return false;
    return true;
  }

  Future<void> _pickLastPeriodDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _lastPeriodStart ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() => _lastPeriodStart = picked);
    }
  }

  Future<void> _handleSave() async {
    if (!_canSave || widget.onSaveCycleInfo == null) return;
    setState(() => _isSaving = true);
    try {
      await widget.onSaveCycleInfo!(
        lastPeriodStart: _lastPeriodStart!,
        periodDurationDays: _durationDays,
        usualCycleLength: _parsedCycleLength,
        isRegular: _isRegular,
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.hasHistory) {
      return _buildMissingDataCard(context);
    }
    return _buildOverviewCard(context);
  }

  Widget _buildMissingDataCard(BuildContext context) {
    final dateText = _lastPeriodStart != null
        ? DateFormat('MMM d, yyyy').format(_lastPeriodStart!)
        : 'Select first day';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.softPurple.withValues(alpha: 0.15),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Period Cycle Overview',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.softPurple,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Help us know about you',
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 14),

          // 1. First day of last period
          Text(
            'First day of your last period',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: _pickLastPeriodDate,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: AppColors.creamWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderGrey),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 18,
                    color: AppColors.softPurple,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    dateText,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: _lastPeriodStart != null
                          ? AppColors.textDark
                          : AppColors.textMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. How many days it lasted
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'How many days did it last?',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
              Row(
                children: [
                  _stepIconButton(
                    icon: Icons.remove,
                    onTap: _durationDays > 1
                        ? () => setState(() => _durationDays--)
                        : null,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      '$_durationDays days',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                  _stepIconButton(
                    icon: Icons.add,
                    onTap: _durationDays < 14
                        ? () => setState(() => _durationDays++)
                        : null,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 3. Usual cycle length (with "Not sure")
          Text(
            'Usual cycle length (days)',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _cycleLengthController,
                  enabled: !_cycleLengthNotSure,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'e.g. 28',
                    filled: true,
                    fillColor: AppColors.creamWhite,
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
                      borderSide: const BorderSide(
                        color: AppColors.softPurple,
                        width: 1.8,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ChoiceChip(
                label: Text(
                  'Not sure',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _cycleLengthNotSure
                        ? Colors.white
                        : AppColors.textDark,
                  ),
                ),
                selected: _cycleLengthNotSure,
                selectedColor: AppColors.softPurple,
                backgroundColor: AppColors.creamWhite,
                side: BorderSide(
                  color: _cycleLengthNotSure
                      ? AppColors.softPurple
                      : AppColors.borderGrey,
                ),
                onSelected: (val) => setState(() => _cycleLengthNotSure = val),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 4. Regularity
          Text(
            'Are your cycles regular?',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _choicePill(
                  label: 'Regular',
                  selected: _isRegular,
                  onTap: () => setState(() => _isRegular = true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _choicePill(
                  label: 'Irregular',
                  selected: !_isRegular,
                  onTap: () => setState(() => _isRegular = false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Text(
            'Note: Cycle estimates are not for contraception or medical diagnosis.',
            style: GoogleFonts.inter(
              fontSize: 11.5,
              color: AppColors.textMedium,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: _canSave ? AppColors.primaryGradient : null,
                color: _canSave ? null : AppColors.softLavender,
              ),
              child: ElevatedButton(
                onPressed: _canSave ? _handleSave : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Save Cycle Info',
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: _canSave ? Colors.white : AppColors.textLight,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepIconButton({
    required IconData icon,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: AppColors.creamWhite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderGrey),
        ),
        child: Icon(icon, size: 18, color: AppColors.textDark),
      ),
    );
  }

  Widget _choicePill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.softPurple : AppColors.creamWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.softPurple : AppColors.borderGrey,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textDark,
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewCard(BuildContext context) {
    final String nextPeriodText;
    if (!widget.isCycleLengthKnown) {
      nextPeriodText = 'Log more periods';
    } else if (widget.isOverdue) {
      nextPeriodText =
          'Overdue by ${widget.overdueDays} day${widget.overdueDays == 1 ? '' : 's'}';
    } else if (!widget.isRegular &&
        widget.estimatedRangeStart != null &&
        widget.estimatedRangeEnd != null) {
      nextPeriodText =
          'Est. ${DateFormat('MMM d').format(widget.estimatedRangeStart!)}–${DateFormat('MMM d').format(widget.estimatedRangeEnd!)}';
    } else if (widget.daysUntilNextPeriod == 0) {
      nextPeriodText = 'Due today';
    } else if (widget.daysUntilNextPeriod == 1) {
      nextPeriodText = 'In 1 day';
    } else {
      nextPeriodText = 'In ${widget.daysUntilNextPeriod} days';
    }

    final String fertilityText =
        widget.isCycleLengthKnown && widget.fertilityWindow.isNotEmpty
            ? widget.fertilityWindow
            : 'Need more logs';

    final String ovulationText = widget.isCycleLengthKnown
        ? (widget.daysUntilOvulation == 0
            ? 'Today'
            : (widget.daysUntilOvulation == 1
                ? 'In 1 day'
                : 'In ${widget.daysUntilOvulation} days'))
        : 'Need more logs';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.paleGreenCard,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
        border: Border.all(
          color: AppColors.borderGrey,
          width: 1.0,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(18.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Period Cycle Overview',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _buildSummaryCard(
                        icon: Icons.water_drop_rounded,
                        label: !widget.isRegular
                            ? 'Next (Estimate)'
                            : 'Next Period',
                        value: nextPeriodText,
                        bgColor: AppColors.blushPinkLight.withValues(alpha: 0.55),
                        iconColor: AppColors.accentCoral,
                        valueColor: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSummaryCard(
                        icon: Icons.wb_sunny_rounded,
                        label: 'Fertility Window',
                        value: fertilityText,
                        bgColor: AppColors.accentOrange.withValues(alpha: 0.22),
                        iconColor: AppColors.accentOrange,
                        valueColor: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSummaryCard(
                        icon: Icons.auto_awesome_rounded,
                        label: 'Ovulation',
                        value: ovulationText,
                        bgColor: AppColors.accentOlive.withValues(alpha: 0.2),
                        iconColor: AppColors.darkGreen,
                        valueColor: AppColors.textDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: AppColors.accentPink,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.calendar_month_rounded,
                        color: AppColors.textDark,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.currentPhase.isNotEmpty
                                ? widget.currentPhase
                                : 'Cycle Active',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textDark,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.isCycleLengthKnown
                                ? 'Day ${widget.currentDay} of ${widget.totalDays}${!widget.isRegular ? ' • Estimated' : ''} • Cycle Overview'
                                : 'Day ${widget.currentDay} • Log more periods to estimate cycle length',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.darkGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.creamWhite,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.borderGrey),
                      ),
                      child: const Icon(
                        Icons.chevron_right_rounded,
                        size: 22,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Note: Cycle estimates are not for contraception or diagnosis.',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColors.textMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard({
    required IconData icon,
    required String label,
    required String value,
    required Color bgColor,
    required Color iconColor,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: iconColor.withValues(alpha: 0.15),
          width: 0.8,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: iconColor),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMedium,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
