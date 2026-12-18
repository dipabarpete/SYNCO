import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/synco_ui.dart';
import '../../../models/reminder_item.dart';

class ReminderFormSheet extends StatefulWidget {
  final ReminderItem? initialItem;
  final Future<bool> Function(ReminderItem item) onSave;
  final Future<void> Function(String id)? onDelete;

  const ReminderFormSheet({
    super.key,
    this.initialItem,
    required this.onSave,
    this.onDelete,
  });

  @override
  State<ReminderFormSheet> createState() => _ReminderFormSheetState();
}

class _ReminderFormSheetState extends State<ReminderFormSheet> {
  late TextEditingController _titleController;
  late TextEditingController _notesController;
  late String _selectedCategory;
  late String _selectedRepeat;
  late List<String> _selectedCustomDays;
  late List<DateTime> _selectedDates;
  late List<TimeOfDay> _selectedTimes;
  late String _selectedColorKey;
  bool _isSaving = false;

  static const List<({
    String name,
    IconData icon,
    Color tint,
    String? assetPath,
  })> _categories = [
    (
      name: 'Water',
      icon: Icons.water_drop_rounded,
      tint: Color(0xFF3B82F6),
      assetPath: null,
    ),
    (
      name: 'Period',
      icon: Icons.local_florist_rounded,
      tint: AppColors.accentPink,
      assetPath: 'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
    ),
    (
      name: 'Medicine',
      icon: Icons.medication_rounded,
      tint: AppColors.accentCoral,
      assetPath: null,
    ),
    (
      name: 'Nutrition',
      icon: Icons.restaurant_rounded,
      tint: AppColors.darkGreen,
      assetPath: 'assets/ICONS/food_scanner.png',
    ),
    (
      name: 'Exercise',
      icon: Icons.self_improvement_rounded,
      tint: AppColors.accentOrange,
      assetPath: null,
    ),
    (
      name: 'Sleep',
      icon: Icons.bedtime_rounded,
      tint: AppColors.accentOlive,
      assetPath: null,
    ),
    (
      name: 'Custom',
      icon: Icons.favorite_rounded,
      tint: AppColors.accentPink,
      assetPath: 'assets/flowers/Crayon-Textured Yellow Flower Sticker.png',
    ),
  ];

  final List<String> _repeatOptions = [
    'Never',
    'Daily',
    'Weekly',
    'Monthly',
    'Every Weekday',
    'Weekends',
    'Custom Days',
  ];

  final List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  final List<Map<String, dynamic>> _colorPalette = [
    {
      'name': 'Pink',
      'color': const Color(0xFFFFE8F0),
      'accent': const Color(0xFFEC4899),
    },
    {
      'name': 'Blue',
      'color': const Color(0xFFE5F2FF),
      'accent': const Color(0xFF3B82F6),
    },
    {
      'name': 'Purple',
      'color': const Color(0xFFEFE8FF),
      'accent': const Color(0xFF8B5CF6),
    },
    {
      'name': 'Green',
      'color': const Color(0xFFE2F5EB),
      'accent': const Color(0xFF10B981),
    },
    {
      'name': 'Peach',
      'color': const Color(0xFFFFEBD9),
      'accent': const Color(0xFFF97316),
    },
    {
      'name': 'Yellow',
      'color': const Color(0xFFFFF7D6),
      'accent': const Color(0xFFEAB308),
    },
    {
      'name': 'Mint',
      'color': const Color(0xFFE4F6EE),
      'accent': const Color(0xFF059669),
    },
  ];

  @override
  void initState() {
    super.initState();
    final item = widget.initialItem;
    _titleController = TextEditingController(text: item?.title ?? '');
    _notesController = TextEditingController(text: item?.notes ?? '');
    _selectedCategory = item?.category ?? 'Water';
    _selectedRepeat = item?.repeatSchedule ?? 'Daily';
    _selectedCustomDays = List.from(item?.customDays ?? []);
    _selectedDates = List.from(item?.selectedDates ?? [DateTime.now()]);
    _selectedTimes = List.from(
      item?.reminderTimes ?? [const TimeOfDay(hour: 9, minute: 0)],
    );
    _selectedColorKey = item?.colorKey ?? 'Pink';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDates.isNotEmpty
          ? _selectedDates.first
          : DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.accentPink,
              onPrimary: Colors.white,
              surface: AppColors.creamWhite,
              onSurface: AppColors.textDark,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (!_selectedDates.any(
          (d) =>
              d.year == picked.year &&
              d.month == picked.month &&
              d.day == picked.day,
        )) {
          _selectedDates.add(picked);
        }
      });
    }
  }

  void _addTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.accentPink,
              onPrimary: Colors.white,
              surface: AppColors.creamWhite,
              onSurface: AppColors.textDark,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        final exists = _selectedTimes.any(
          (t) => t.hour == picked.hour && t.minute == picked.minute,
        );
        if (!exists) {
          _selectedTimes.add(picked);
        }
      });
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a reminder title')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final id =
          widget.initialItem?.id ??
          'rem_${DateTime.now().millisecondsSinceEpoch}';

      final newItem = ReminderItem(
        id: id,
        title: _titleController.text.trim(),
        category: _selectedCategory,
        subtitle: _notesController.text.isNotEmpty
            ? _notesController.text.trim()
            : 'Scheduled Reminder',
        selectedDates: _selectedDates,
        repeatSchedule: _selectedRepeat,
        customDays: _selectedCustomDays,
        reminderTimes: _selectedTimes,
        colorKey: _selectedColorKey,
        notes: _notesController.text.trim(),
        isEnabled: widget.initialItem?.isEnabled ?? true,
      );

      final notificationOk = await widget.onSave(newItem);
      if (mounted) {
        Navigator.pop(context, notificationOk);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute $period';
  }

  TextStyle get _sectionLabelStyle => GoogleFonts.inter(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: AppColors.textMedium,
      );

  InputDecoration _inputDecoration(String hintText) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: GoogleFonts.inter(
        fontSize: 13.5,
        color: AppColors.textLight,
      ),
      filled: true,
      fillColor: AppColors.pureWhite,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.borderGrey),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.borderGrey),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.accentPink, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.initialItem != null;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.88;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;

    return Material(
      color: AppColors.creamWhite,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: Padding(
          padding: EdgeInsets.only(bottom: viewInsetsBottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Compact Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 16, 12),
                child: Column(
                  children: [
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.borderGrey,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset(
                          'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
                          width: 26,
                          height: 26,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.local_florist_rounded,
                            color: AppColors.accentPink,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEdit ? 'Edit Reminder' : 'Create Reminder',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkGreen,
                                  height: 1.15,
                                ),
                              ),
                              Text(
                                'A little reminder for a better day.',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: AppColors.textMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Material(
                          color: AppColors.pureWhite,
                          shape: const CircleBorder(
                            side: BorderSide(color: AppColors.borderGrey),
                          ),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.pop(context),
                            child: const SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: AppColors.textDark,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: AppColors.borderGrey.withValues(alpha: 0.65),
              ),

              // 2. Scrollable Open Form Body
              Flexible(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      Text('Reminder Title', style: _sectionLabelStyle),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _titleController,
                        textCapitalization: TextCapitalization.sentences,
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textDark,
                        ),
                        decoration: _inputDecoration(
                          'e.g. Drink Water, Take Supplements',
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Compact Category Chips
                      Text('Category', style: _sectionLabelStyle),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _categories.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final cat = _categories[index];
                            final isSelected = _selectedCategory == cat.name;
                            return GestureDetector(
                              onTap: () =>
                                  setState(() => _selectedCategory = cat.name),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.babyPink
                                      : AppColors.pureWhite,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.accentPink
                                        : AppColors.borderGrey,
                                    width: isSelected ? 1.4 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (cat.assetPath != null)
                                      Image.asset(
                                        cat.assetPath!,
                                        width: 16,
                                        height: 16,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, _, _) => Icon(
                                          cat.icon,
                                          size: 16,
                                          color: cat.tint,
                                        ),
                                      )
                                    else
                                      Icon(
                                        cat.icon,
                                        size: 16,
                                        color: isSelected
                                            ? AppColors.accentPink
                                            : cat.tint,
                                      ),
                                    const SizedBox(width: 6),
                                    Text(
                                      cat.name,
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Balanced 2-Column Date & Repeat
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Date', style: _sectionLabelStyle),
                                const SizedBox(height: 8),
                                InkWell(
                                  onTap: _pickDate,
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    height: 44,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.pureWhite,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppColors.borderGrey,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.calendar_today_rounded,
                                          size: 15,
                                          color: AppColors.accentPink,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _selectedDates.isEmpty
                                                ? 'Select date'
                                                : DateFormat('MMM d, yyyy')
                                                    .format(
                                                      _selectedDates.first,
                                                    ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textDark,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Repeat', style: _sectionLabelStyle),
                                const SizedBox(height: 8),
                                Container(
                                  height: 44,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.paleGreenCard,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.borderGrey,
                                    ),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: _selectedRepeat,
                                      isExpanded: true,
                                      dropdownColor: AppColors.creamWhite,
                                      icon: const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 20,
                                        color: AppColors.darkGreen,
                                      ),
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textDark,
                                      ),
                                      items: _repeatOptions.map((opt) {
                                        return DropdownMenuItem(
                                          value: opt,
                                          child: Text(
                                            opt,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        );
                                      }).toList(),
                                      onChanged: (val) {
                                        if (val != null) {
                                          setState(() => _selectedRepeat = val);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      if (_selectedDates.length > 1) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _selectedDates.map((date) {
                            return Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(DateFormat('MMM d').format(date)),
                              labelStyle: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textDark,
                              ),
                              backgroundColor: AppColors.babyPink,
                              deleteIcon: const Icon(
                                Icons.close_rounded,
                                size: 14,
                              ),
                              onDeleted: () => setState(
                                () => _selectedDates.remove(date),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                                side: BorderSide.none,
                              ),
                            );
                          }).toList(),
                        ),
                      ],

                      if (_selectedRepeat == 'Custom Days') ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _weekdays.map((day) {
                            final isSelected =
                                _selectedCustomDays.contains(day);
                            return GestureDetector(
                              onTap: () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedCustomDays.remove(day);
                                  } else {
                                    _selectedCustomDays.add(day);
                                  }
                                });
                              },
                              child: Container(
                                width: 34,
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.accentPink
                                      : AppColors.pureWhite,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.accentPink
                                        : AppColors.borderGrey,
                                  ),
                                ),
                                child: Text(
                                  day.substring(0, 2),
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.textDark,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],

                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Divider(
                          height: 1,
                          color: AppColors.borderGrey.withValues(alpha: 0.65),
                        ),
                      ),

                      // Compact Reminder Times
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Reminder Times', style: _sectionLabelStyle),
                          TextButton.icon(
                            onPressed: _addTime,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              foregroundColor: AppColors.darkGreen,
                            ),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: Text(
                              'Add Time',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _selectedTimes.map((time) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.pureWhite,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.borderGrey),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.access_time_rounded,
                                  size: 14,
                                  color: AppColors.accentPink,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _formatTime(time),
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                if (_selectedTimes.length > 1) ...[
                                  const SizedBox(width: 5),
                                  GestureDetector(
                                    onTap: () => setState(
                                      () => _selectedTimes.remove(time),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 14,
                                      color: AppColors.textLight,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),

                      // Card Color Swatches (open section)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Card Color', style: _sectionLabelStyle),
                          Text(
                            _selectedColorKey,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textLight,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: _colorPalette.map((cp) {
                          final isSelected = _selectedColorKey == cp['name'];
                          final accent = cp['accent'] as Color;
                          return GestureDetector(
                            onTap: () => setState(
                              () => _selectedColorKey = cp['name'] as String,
                            ),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: cp['color'] as Color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? accent
                                      : AppColors.borderGrey,
                                  width: isSelected ? 2.2 : 1.0,
                                ),
                              ),
                              child: isSelected
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: accent,
                                    )
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),

                      // Notes
                      Text('Notes (Optional)', style: _sectionLabelStyle),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notesController,
                        maxLines: 3,
                        minLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          color: AppColors.textDark,
                        ),
                        decoration: _inputDecoration(
                          'Add a gentle note or dose reminder...',
                        ),
                      ),

                      if (isEdit && widget.onDelete != null) ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await widget.onDelete!(widget.initialItem!.id);
                              if (context.mounted) {
                                Navigator.pop(context);
                              }
                            },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: AppColors.accentCoral,
                            ),
                            label: Text(
                              'Delete Reminder',
                              style: GoogleFonts.inter(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accentCoral,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: AppColors.accentCoral,
                                width: 1.0,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // 3. Fixed Opaque Bottom CTA
              Container(
                decoration: BoxDecoration(
                  color: AppColors.creamWhite,
                  border: Border(
                    top: BorderSide(
                      color: AppColors.borderGrey.withValues(alpha: 0.65),
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    child: SyncoPillButton(
                      label: isEdit ? 'Update Reminder' : 'Save Reminder',
                      isLoading: _isSaving,
                      onPressed: _isSaving ? null : _save,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
