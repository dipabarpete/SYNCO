import '../models/lab_report_models.dart';

class PlanSection {
  final String title;
  final List<String> bullets;
  final String lottieAsset;

  const PlanSection({
    required this.title,
    required this.bullets,
    required this.lottieAsset,
  });
}

class ResolvedWellnessPlan {
  final bool blockedUnder18;
  final bool showConsultDoctorPopup;
  final bool showPregnancyDoctorPopupOnly;
  final bool showSeeDoctorSoonBanner;
  final bool dietConsultPopup;
  final bool exerciseConsultPopup;
  final String? dietHoldMessage;
  final String? exerciseHoldMessage;
  final PlanSection? dietPlan;
  final PlanSection? exercisePlan;

  const ResolvedWellnessPlan({
    this.blockedUnder18 = false,
    this.showConsultDoctorPopup = false,
    this.showPregnancyDoctorPopupOnly = false,
    this.showSeeDoctorSoonBanner = false,
    this.dietConsultPopup = false,
    this.exerciseConsultPopup = false,
    this.dietHoldMessage,
    this.exerciseHoldMessage,
    this.dietPlan,
    this.exercisePlan,
  });
}

/// Fixed wellness content and deterministic safety overrides.
///
/// Never includes medicines, supplement doses, or calorie targets.
class FixedWellnessPlans {
  static const List<String> dietOptions = [
    'Balanced',
    'Low sugar',
    'Low fat',
    'High fibre and protein',
    'Not sure',
  ];

  static const List<String> exerciseOptions = [
    'Walking',
    'Yoga and stretching',
    'Light strength',
    'Cardio',
    'Not sure',
  ];

  static const List<String> commonAllergies = [
    'Dairy',
    'Nuts',
    'Gluten',
    'Eggs',
    'Soy',
    'Shellfish',
  ];

  static ResolvedWellnessPlan resolve({
    required bool isUnder18,
    required LabSafetyAnswers safety,
    required bool hasVeryAbnormal,
  }) {
    if (isUnder18) {
      return const ResolvedWellnessPlan(blockedUnder18: true);
    }

    if (safety.pregnancyStatus == 'Yes' ||
        safety.pregnancyStatus == 'Not sure') {
      return ResolvedWellnessPlan(
        showPregnancyDoctorPopupOnly: true,
        showSeeDoctorSoonBanner: hasVeryAbnormal,
      );
    }

    if (safety.doctorAdvisedPlan != true) {
      return ResolvedWellnessPlan(
        showConsultDoctorPopup: true,
        showSeeDoctorSoonBanner: hasVeryAbnormal,
      );
    }

    // Diet resolution
    PlanSection? dietPlan;
    bool dietConsultPopup = false;
    String? dietHoldMessage;

    if (safety.hasEatingDisorderHistory) {
      dietHoldMessage =
          'Because you shared a history of an eating disorder, no diet plan is shown. Please work with your doctor or care team.';
    } else if (safety.dietAdvised == null || safety.dietAdvised == 'Not sure') {
      dietConsultPopup = true;
    } else {
      dietPlan = _buildDietPlan(
        dietType: hasVeryAbnormal ? 'Balanced' : safety.dietAdvised!,
        foodPreference: safety.foodPreference,
        allergies: safety.foodAllergies,
        gentleOnly: hasVeryAbnormal,
      );
    }

    // Exercise resolution
    PlanSection? exercisePlan;
    bool exerciseConsultPopup = false;
    String? exerciseHoldMessage;

    final unClearedHeart =
        safety.hasHeartBpSugarProblem && !safety.heartBpSugarClearedByDoctor;
    final unClearedInjury = safety.hasInjury && !safety.injuryClearedByDoctor;

    if (unClearedHeart || unClearedInjury) {
      final reasons = <String>[
        if (unClearedHeart) 'heart/BP/sugar condition',
        if (unClearedInjury) 'injury',
      ].join(' and ');
      exerciseHoldMessage =
          'Exercise plan is paused until you confirm your doctor cleared your $reasons.';
    } else if (safety.exerciseAdvised == null ||
        safety.exerciseAdvised == 'Not sure') {
      exerciseConsultPopup = true;
    } else {
      final requested = hasVeryAbnormal && safety.exerciseAdvised == 'Cardio'
          ? 'Walking'
          : safety.exerciseAdvised!;
      exercisePlan = _buildExercisePlan(
        exerciseType: requested,
        gentleOnly: hasVeryAbnormal,
      );
    }

    return ResolvedWellnessPlan(
      showSeeDoctorSoonBanner: hasVeryAbnormal,
      dietConsultPopup: dietConsultPopup,
      exerciseConsultPopup: exerciseConsultPopup,
      dietHoldMessage: dietHoldMessage,
      exerciseHoldMessage: exerciseHoldMessage,
      dietPlan: dietPlan,
      exercisePlan: exercisePlan,
    );
  }

  static PlanSection _buildDietPlan({
    required String dietType,
    required String foodPreference,
    required List<String> allergies,
    required bool gentleOnly,
  }) {
    final isVeg = foodPreference.toLowerCase().startsWith('veg');
    final lowerAllergies = allergies.map((a) => a.toLowerCase()).toSet();

    final baseMap = <String, List<String>>{
      'Balanced': [
        'Build regular meals with whole grains, colourful vegetables, and a gentle source of protein.',
        if (isVeg)
          'Include lentils, chickpeas, tofu, or seeds across meals.'
        else
          'Include fish, poultry, lentils, or beans across meals.',
        'Stay steadily hydrated with water throughout the day.',
      ],
      'Low sugar': [
        'Choose whole fruits and minimally processed grains over sweetened drinks or desserts.',
        'Pair carbohydrates with fibre and protein to keep energy steady.',
        if (isVeg)
          'Prefer unsweetened plant or dal-based snacks like roasted chana or hummus.'
        else
          'Prefer unsweetened savoury snacks like boiled eggs or grilled protein.',
      ],
      'Low fat': [
        'Prefer steaming, grilling, or light sautéing instead of deep-frying.',
        'Focus on vegetables, fruits, whole grains, and lean proteins.',
        if (isVeg)
          'Use legumes, beans, and steamed vegetables as meal staples.'
        else
          'Choose lean poultry or white fish prepared with minimal oil.',
      ],
      'High fibre and protein': [
        'Add leafy greens, vegetables, seeds, and legumes to every main meal.',
        if (isVeg)
          'Include dal, moong, quinoa, tofu, or paneer where tolerated.'
        else
          'Include eggs, fish, lean chicken, or lentils where tolerated.',
        'Increase fibre gradually alongside regular water intake.',
      ],
    };

    final rawBullets = List<String>.from(
      baseMap[dietType] ?? baseMap['Balanced']!,
    );

    final filtered = rawBullets.where((line) {
      final l = line.toLowerCase();
      if (lowerAllergies.contains('dairy') &&
          (l.contains('paneer') || l.contains('yogurt') || l.contains('milk'))) {
        return false;
      }
      if (lowerAllergies.contains('eggs') && l.contains('egg')) return false;
      if (lowerAllergies.contains('soy') && l.contains('tofu')) return false;
      if (lowerAllergies.contains('nuts') && l.contains('nut')) return false;
      if (lowerAllergies.contains('gluten') && l.contains('wheat')) return false;
      return true;
    }).toList();

    if (allergies.isNotEmpty) {
      filtered.add('Avoid your listed allergens: ${allergies.join(', ')}.');
    }
    if (gentleOnly) {
      filtered.add(
        'Keep meals gentle and simple until you review these results with your doctor.',
      );
    }

    return PlanSection(
      title: gentleOnly ? 'Gentle $dietType Guidance' : '$dietType Meal Guidance',
      bullets: filtered,
      lottieAsset: 'assets/lottie/diet_plan.json',
    );
  }

  static PlanSection _buildExercisePlan({
    required String exerciseType,
    required bool gentleOnly,
  }) {
    final map = <String, List<String>>{
      'Walking': [
        'Take an easy, comfortable-pace walk on flat ground.',
        'Start with a short duration and stop right away if you feel dizzy or tired.',
      ],
      'Yoga and stretching': [
        'Practice gentle breathing and slow mobility stretches.',
        'Avoid deep twists or intense holds; move only within comfort.',
      ],
      'Light strength': [
        'Use bodyweight or very light resistance with controlled breathing.',
        'Rest between movements and avoid straining.',
      ],
      'Cardio': [
        'Choose steady, low-impact movement such as brisk walking or light cycling.',
        'Keep intensity conversational so you can speak comfortably.',
      ],
    };

    final bullets = List<String>.from(map[exerciseType] ?? map['Walking']!);
    if (gentleOnly) {
      bullets.add('Keep activity very gentle until your doctor reviews your report.');
    }

    return PlanSection(
      title: gentleOnly
          ? 'Gentle $exerciseType Guidance'
          : '$exerciseType Movement Guidance',
      bullets: bullets,
      lottieAsset: 'assets/lottie/exercise_plan.json',
    );
  }
}
