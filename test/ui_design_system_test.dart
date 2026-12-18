import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hersync/core/theme/app_colors.dart';
import 'package:hersync/core/widgets/synco_ui.dart';
import 'package:hersync/features/home/widgets/period_cycle_overview_card.dart';

void main() {
  test('AppColors status tokens and spacing/radii follow palette & 8pt scale', () {
    expect(AppColors.creamWhite, const Color(0xFFF3E8D8));
    expect(AppColors.accentPink, const Color(0xFFF780AC));
    expect(AppColors.accentOrange, const Color(0xFFF4A631));
    expect(AppColors.accentCoral, const Color(0xFFEE5A40));
    expect(AppColors.accentOlive, const Color(0xFFA89830));
    expect(AppColors.darkGreen, const Color(0xFF3F5E0E));
    expect(AppColors.paleGreenCard, const Color(0xFFF0F6EA));
    expect(AppColors.textDark, const Color(0xFF222222));

    expect(AppSpacing.xs, 4);
    expect(AppSpacing.sm, 8);
    expect(AppSpacing.md, 12);
    expect(AppSpacing.lg, 16);
    expect(AppSpacing.xl, 24);
    expect(AppSpacing.xxl, 32);

    expect(AppRadii.sm, 12);
    expect(AppRadii.md, 20);
    expect(AppRadii.lg, 24);
    expect(AppRadii.xl, 28);
    expect(AppRadii.pill, 999);
  });

  testWidgets('SyncoSectionHeader, SyncoStatusBadge, and SyncoStateView render cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                SyncoSectionHeader(
                  title: 'Cycle Overview',
                  subtitle: 'Updated from your logs',
                  trailing: SyncoStatusBadge(label: 'Regular'),
                ),
                SizedBox(height: AppSpacing.lg),
                Expanded(
                  child: SyncoStateView(
                    title: 'All caught up',
                    subtitle: 'No pending notifications.',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cycle Overview'), findsOneWidget);
    expect(find.text('Regular'), findsOneWidget);
    expect(find.text('All caught up'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PeriodCycleOverviewCard formats singular/plural/zero days cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: PeriodCycleOverviewCard(
              hasHistory: true,
              isCycleLengthKnown: true,
              isRegular: true,
              isOverdue: false,
              overdueDays: 0,
              daysUntilNextPeriod: 1,
              daysUntilOvulation: 0,
              currentDay: 14,
              totalDays: 28,
              currentPhase: 'Ovulation Phase',
              fertilityWindow: 'Days 11–16',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('In 1 day'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('In 1 Days'), findsNothing);
    expect(find.text('In 0 Days'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
