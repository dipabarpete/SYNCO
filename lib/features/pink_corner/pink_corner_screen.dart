import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../learn/widgets/doctor_prescribed_section.dart';
import '../wellness/women_exercise_screen.dart';
import 'learn_topic_detail_screen.dart';
import 'menstrual_health_screen.dart';
import 'nutrition_screen.dart';
import 'pcos_article_screen.dart';
import 'providers/learn_provider.dart';
import 'report_learn_plan_screen.dart';
import 'reproductive_health_screen.dart';
import 'stress_wellbeing_screen.dart';
import 'widgets/learn_hero_card.dart';
import 'widgets/learn_ui_widgets.dart';
import 'widgets/topic_card.dart';
import 'widgets/your_movement_card.dart';

class PinkCornerScreen extends ConsumerWidget {
  const PinkCornerScreen({super.key});

  static List<LearnTopicConfig> _buildTopics(BuildContext context) {
    return [
      LearnTopicConfig(
        id: 'pcos',
        title: 'PCOS / PCOD',
        subtitle: '5 guides',
        heroDescription:
            'Understand hormonal balance, insulin resistance, and everyday PCOS care.',
        icon: Icons.spa_rounded,
        accentColor: AppColors.softPurple,
        backgroundColor: const Color(0xFFF4EFFB),
        fullGuideBuilder: (_) => const PcosArticleScreen(),
        articles: const [
          LearnArticleItem(
            title: 'What Is PCOS & How Does It Affect Cycles?',
            description: 'Clear breakdown of ovulation, hormones, and symptoms.',
            body:
                'Polycystic Ovary Syndrome (PCOS) is a common hormonal condition that can cause irregular periods, elevated androgens, or ovarian follicles. Small, steady lifestyle habits and medical follow-ups help manage symptoms calmly.',
            category: LearnArticleFilter.basics,
            readTime: '3 min read',
            icon: Icons.spa_outlined,
          ),
          LearnArticleItem(
            title: 'Gentle Daily Habits for Insulin Balance',
            description: 'Simple meal timing, fibre, and light post-meal walks.',
            body:
                'Pairing balanced protein and fibre with slow, enjoyable movement such as a 10-minute walk after meals supports steady blood sugar and daily energy.',
            category: LearnArticleFilter.tips,
            readTime: '4 min read',
            icon: Icons.directions_walk_rounded,
          ),
          LearnArticleItem(
            title: 'Myth: PCOS Means You Can Never Have Regular Cycles',
            description: 'Why cycle patterns can improve with targeted care.',
            body:
                'Many women with PCOS experience more predictable cycles over time through consistent sleep, stress care, balanced nutrition, and personalized guidance from their doctor.',
            category: LearnArticleFilter.myths,
            readTime: '2 min read',
            icon: Icons.fact_check_outlined,
          ),
          LearnArticleItem(
            title: 'Questions to Ask Your Gynaecologist',
            description: 'Preparing for lab tests, ultrasounds, and follow-ups.',
            body:
                'Bring your cycle logs and recent lab reports to your appointment. Ask which hormone or metabolic markers matter most for your symptoms and when to recheck them.',
            category: LearnArticleFilter.doctorAdvice,
            readTime: '3 min read',
            icon: Icons.medical_information_outlined,
          ),
        ],
      ),
      LearnTopicConfig(
        id: 'menstrual',
        title: 'Menstrual Health',
        subtitle: '10 guides',
        heroDescription:
            'Cycle phases, period comfort, flow tracking, and when to check in.',
        icon: Icons.water_drop_rounded,
        accentColor: AppColors.deepRose,
        backgroundColor: const Color(0xFFFFF0F4),
        fullGuideBuilder: (_) => const MenstrualHealthScreen(),
        articles: const [
          LearnArticleItem(
            title: 'The Four Phases of Your Menstrual Cycle',
            description: 'Menstrual, follicular, ovulation, and luteal explained.',
            body:
                'Your cycle moves through four natural hormonal shifts each month. Noticing your energy and mood in each phase helps you plan rest and movement gently.',
            category: LearnArticleFilter.basics,
            readTime: '3 min read',
            icon: Icons.water_drop_outlined,
          ),
          LearnArticleItem(
            title: 'Soothing Period Cramps Naturally',
            description: 'Warmth, hydration, and gentle floor stretches.',
            body:
                'A warm heating pad, steady hydration, and restorative poses like Cobra Pose or gentle belly breathing can help ease lower-belly tightness.',
            category: LearnArticleFilter.tips,
            readTime: '3 min read',
            icon: Icons.favorite_border_rounded,
          ),
          LearnArticleItem(
            title: 'When Heavy Bleeding Needs Medical Review',
            description: 'Signs that warrant checking in with your doctor.',
            body:
                'Soaking through a pad or tampon every hour for two consecutive hours, passing large clots, or feeling dizzy are clear reasons to consult a healthcare professional.',
            category: LearnArticleFilter.doctorAdvice,
            readTime: '3 min read',
            icon: Icons.health_and_safety_outlined,
          ),
        ],
      ),
      LearnTopicConfig(
        id: 'reproductive',
        title: 'Reproductive Health',
        subtitle: 'Tips & guides',
        heroDescription:
            'Fertility awareness, ovulation signs, and preventive wellness.',
        icon: Icons.favorite_rounded,
        accentColor: AppColors.accentPink,
        backgroundColor: const Color(0xFFFCEAF1),
        fullGuideBuilder: (_) => const ReproductiveHealthScreen(),
        articles: const [
          LearnArticleItem(
            title: 'Understanding Ovulation & Fertile Windows',
            description: 'How basal signals and cycle tracking work together.',
            body:
                'Ovulation typically occurs mid-cycle, though timing varies from person to person. Tracking multiple cycles builds a clearer personal picture.',
            category: LearnArticleFilter.basics,
            readTime: '3 min read',
            icon: Icons.favorite_border_rounded,
          ),
          LearnArticleItem(
            title: 'Myth: Every Cycle Must Be Exactly 28 Days',
            description: 'Why healthy cycles vary between 21 and 35 days.',
            body:
                'A normal adult menstrual cycle can range from 21 to 35 days. Small shifts due to travel, sleep, or stress are common.',
            category: LearnArticleFilter.myths,
            readTime: '2 min read',
            icon: Icons.fact_check_outlined,
          ),
          LearnArticleItem(
            title: 'Annual Checkups & Preventive Screenings',
            description: 'Staying proactive with routine reproductive care.',
            body:
                'Routine checkups help catch nutrient deficiencies, thyroid changes, or infections early—even when you feel well.',
            category: LearnArticleFilter.doctorAdvice,
            readTime: '3 min read',
            icon: Icons.medical_services_outlined,
          ),
        ],
      ),
      LearnTopicConfig(
        id: 'nutrition',
        title: 'Nutrition',
        subtitle: 'Meals & tips',
        heroDescription:
            'Nourishing everyday Indian foods to support energy and cycle comfort.',
        icon: Icons.restaurant_rounded,
        accentColor: AppColors.accentOrange,
        backgroundColor: const Color(0xFFFFF4E8),
        fullGuideBuilder: (_) => const NutritionScreen(),
        articles: const [
          LearnArticleItem(
            title: 'Building a Balanced Indian Thali for Hormone Health',
            description: 'Combining complex carbs, dal, greens, and healthy fats.',
            body:
                'Filling half your plate with seasonal sabzi and salad, alongside dal, curd, and whole grains like roti or millet, keeps meals satisfying and steady.',
            category: LearnArticleFilter.basics,
            readTime: '3 min read',
            icon: Icons.restaurant_menu_rounded,
          ),
          LearnArticleItem(
            title: 'Iron & Vitamin C Pairings for Period Days',
            description: 'Simple kitchen combos like palak, chana, and lemon.',
            body:
                'Adding a squeeze of fresh lemon or amla alongside plant iron sources like palak, masoor dal, or roasted chana helps your body absorb iron better.',
            category: LearnArticleFilter.tips,
            readTime: '3 min read',
            icon: Icons.eco_outlined,
          ),
          LearnArticleItem(
            title: 'Myth: You Must Cut Out All Carbs for PCOS',
            description: 'Why slow, high-fibre carbs support steady energy.',
            body:
                'Extreme restriction often backfires. Choosing whole, fibre-rich carbs paired with protein and healthy fats supports sustainable balance.',
            category: LearnArticleFilter.myths,
            readTime: '2 min read',
            icon: Icons.fact_check_outlined,
          ),
        ],
      ),
      LearnTopicConfig(
        id: 'stress',
        title: 'Stress & Wellbeing',
        subtitle: 'Calm & sleep',
        heroDescription:
            'Restorative breathing, sleep hygiene, and gentle nervous system care.',
        icon: Icons.self_improvement_rounded,
        accentColor: const Color(0xFF45B69C),
        backgroundColor: const Color(0xFFEEF8F1),
        fullGuideBuilder: (_) => const StressWellbeingScreen(),
        articles: const [
          LearnArticleItem(
            title: 'How Stress Influences Your Cycle & Cortisol',
            description: 'The gentle link between rest, sleep, and hormone rhythm.',
            body:
                'Long periods of high stress can temporarily shift ovulation timing and deepen fatigue. Short daily pauses help your nervous system settle.',
            category: LearnArticleFilter.basics,
            readTime: '3 min read',
            icon: Icons.self_improvement_outlined,
          ),
          LearnArticleItem(
            title: '3-Minute Box Breathing Before Bed',
            description: 'A quiet reset when your mind feels busy at night.',
            body:
                'Inhale for 4 counts, hold gently for 4, exhale for 4, and pause for 4. Repeating 4 rounds signals safety and calm to your body.',
            category: LearnArticleFilter.tips,
            readTime: '2 min read',
            icon: Icons.air_rounded,
          ),
        ],
      ),
      const LearnTopicConfig(
        id: 'exercise',
        title: 'Exercise & Movements',
        subtitle: '4 routines',
        heroDescription:
            'Cycle-aware yoga, walking, and gentle movement with guided timers.',
        icon: Icons.fitness_center_rounded,
        accentColor: Color(0xFF5B7FFF),
        backgroundColor: Color(0xFFEEF4FF),
        articles: [],
      ),
    ];
  }

  void _openTopic(BuildContext context, LearnTopicConfig topic) {
    if (topic.id == 'exercise') {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const WomenExerciseScreen(),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, _, _) => LearnTopicDetailScreen(
          topic: topic,
          heroTag: 'topic_hero_${topic.id}',
        ),
        transitionsBuilder: (_, animation, _, child) {
          final offset = Tween<Offset>(
            begin: const Offset(0.06, 0),
            end: Offset.zero,
          ).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          );
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: offset, child: child),
          );
        },
      ),
    );
  }

  void _openRandomTip(BuildContext context, List<LearnTopicConfig> topics) {
    final articleTopics =
        topics.where((t) => t.articles.isNotEmpty).toList();
    if (articleTopics.isEmpty) return;
    final rng = math.Random();
    final topic = articleTopics[rng.nextInt(articleTopics.length)];
    final article = topic.articles[rng.nextInt(topic.articles.length)];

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
                    '🌸 Daily tip · ${topic.title}',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  article.title,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  article.body,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    color: AppColors.textDark,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _openTopic(context, topic);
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
                      'Read more in ${topic.title}',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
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
  }

  void _openSearchSheet(BuildContext context, List<LearnTopicConfig> topics) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _TopicSearchSheet(
        topics: topics,
        onSelectTopic: (t) {
          Navigator.of(ctx).pop();
          _openTopic(context, t);
        },
      ),
    );
  }

  Widget _buildFaqShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Column(
        children: List.generate(
          3,
          (index) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final faqsAsync = ref.watch(faqsProvider);
    final topics = _buildTopics(context);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: SyncoFloralBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                0,
                0,
                0,
                120 + bottomPadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Scrollable Header
                  AppHeader(
                    title: 'Learn',
                    leftIcon: Icons.menu_book_rounded,
                    rightIcon: Icons.search_rounded,
                    rightTooltip: 'Search topics',
                    onRightTap: () => _openSearchSheet(context, topics),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),

                        // 2. Hero Card
                        LearnHeroCard(
                          onDailyTipTap: () => _openRandomTip(context, topics),
                        ),
                        const SizedBox(height: 16),

                        // 3. Your Movement Card
                        const YourMovementCard(),
                        const SizedBox(height: 16),

                        // 4. Your Report Diet & Exercise Plan Card (Existing Kyra/Report System)
                        PlanCard(
                          title: 'Your Report Diet & Exercise Plan',
                          subtitle:
                              'Based on Your Health Report · Weekly Indian meal table & gentle movement',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const ReportLearnPlanScreen(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 16),

                        // 4b. Separate Doctor Prescribed Plans Section
                        const DoctorPrescribedSection(),
                        const SizedBox(height: 24),

                        // 5. Explore Topics (2-column grid)
                        LearnSectionHeader(
                          title: 'Explore Topics',
                          actionLabel: 'See all',
                          onActionTap: () => _openSearchSheet(context, topics),
                        ),
                        const SizedBox(height: 12),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: topics.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 1.08,
                          ),
                          itemBuilder: (context, index) {
                            final topic = topics[index];
                            return TopicCard(
                              title: topic.title,
                              subtitle: topic.subtitle,
                              icon: topic.icon,
                              backgroundColor: topic.backgroundColor,
                              borderColor: topic.accentColor.withValues(
                                alpha: 0.35,
                              ),
                              iconColor: topic.accentColor,
                              heroTag: 'topic_hero_${topic.id}',
                              onTap: () => _openTopic(context, topic),
                            );
                          },
                        ),
                        const SizedBox(height: 24),

                        // 6. FAQs Answered
                        const LearnSectionHeader(title: 'FAQs Answered'),
                        const SizedBox(height: 12),
                        faqsAsync.when(
                          data: (faqs) {
                            if (faqs.isEmpty) {
                              return Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: AppColors.pureWhite,
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: AppColors.shadowColor,
                                      blurRadius: 8,
                                      offset: Offset(0, 3),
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
                                        Icons.chat_bubble_outline_rounded,
                                        color: AppColors.accentPink,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'No FAQs yet, check back soon 🌸',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.inter(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textMedium,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }
                            return Column(
                              children: faqs
                                  .map(
                                    (faq) => FaqTile(
                                      question: faq.question,
                                      answer: faq.answer,
                                    ),
                                  )
                                  .toList(),
                            );
                          },
                          loading: _buildFaqShimmer,
                          error: (_, _) => Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.accentCoral.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  color: AppColors.accentCoral,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Could not load FAQs right now. Please try again later.',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopicSearchSheet extends StatefulWidget {
  final List<LearnTopicConfig> topics;
  final ValueChanged<LearnTopicConfig> onSelectTopic;

  const _TopicSearchSheet({
    required this.topics,
    required this.onSelectTopic,
  });

  @override
  State<_TopicSearchSheet> createState() => _TopicSearchSheetState();
}

class _TopicSearchSheetState extends State<_TopicSearchSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.topics
        : widget.topics
            .where(
              (t) =>
                  t.title.toLowerCase().contains(q) ||
                  t.heroDescription.toLowerCase().contains(q),
            )
            .toList();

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
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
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
                'Browse Topics',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search PCOS, cramps, nutrition...',
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.darkGreen,
                  ),
                  filled: true,
                  fillColor: AppColors.pureWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (final topic in filtered)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: topic.backgroundColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(topic.icon, color: topic.accentColor, size: 20),
                  ),
                  title: Text(
                    topic.title,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.textDark,
                    ),
                  ),
                  subtitle: Text(
                    topic.subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textMedium,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMedium,
                  ),
                  onTap: () => widget.onSelectTopic(topic),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
