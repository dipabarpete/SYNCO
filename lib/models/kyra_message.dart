import '../features/pink_corner/data/report_learn_plan_content.dart';
import '../features/wellness/women_exercise_model.dart';

enum KyraSender {
  user,
  kyra,
}

class KyraMessage {
  final String id;
  final KyraSender sender;
  final String text;
  final DateTime timestamp;
  final List<String>? actionButtons; // Suggested quick replies
  final String? labReportInsight; // Optional lab report analysis summary
  final String? foodRecommendation; // Optional food suggestion card
  final List<WomenExercise>? exercises; // Optional cycle/report-filtered exercises
  final DayMealPlan? todayMealPlan; // Optional today's meal plan from Report Plan
  final String? mealPlanHoldReason; // Optional hold message if diet is on hold
  final bool showReportPlanButton; // Shows "View full weekly plan" button

  KyraMessage({
    required this.id,
    required this.sender,
    required this.text,
    required this.timestamp,
    this.actionButtons,
    this.labReportInsight,
    this.foodRecommendation,
    this.exercises,
    this.todayMealPlan,
    this.mealPlanHoldReason,
    this.showReportPlanButton = false,
  });
}
