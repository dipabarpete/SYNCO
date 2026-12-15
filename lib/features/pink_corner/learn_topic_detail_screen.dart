import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import 'widgets/learn_ui_widgets.dart';

enum LearnArticleFilter {
  all,
  basics,
  tips,
  myths,
  doctorAdvice,
}

extension LearnArticleFilterX on LearnArticleFilter {
  String get label {
    switch (this) {
      case LearnArticleFilter.all:
        return 'All';
      case LearnArticleFilter.basics:
        return 'Basics';
      case LearnArticleFilter.tips:
        return 'Tips';
      case LearnArticleFilter.myths:
        return 'Myths';
      case LearnArticleFilter.doctorAdvice:
        return 'Doctor advice';
    }
  }
}

class LearnArticleItem {
  final String title;
  final String description;
  final String body;
  final LearnArticleFilter category;
  final String readTime;
  final IconData icon;

  const LearnArticleItem({
    required this.title,
    required this.description,
    required this.body,
    required this.category,
    this.readTime = '3 min read',
    this.icon = Icons.menu_book_rounded,
  });
}

class LearnTopicConfig {
  final String id;
  final String title;
  final String subtitle;
  final String heroDescription;
  final IconData icon;
  final Color accentColor;
  final Color backgroundColor;
  final List<LearnArticleItem> articles;
  final WidgetBuilder? fullGuideBuilder;

  const LearnTopicConfig({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.heroDescription,
    required this.icon,
    required this.accentColor,
    required this.backgroundColor,
    required this.articles,
    this.fullGuideBuilder,
  });
}

class LearnTopicDetailScreen extends StatefulWidget {
  final LearnTopicConfig topic;
  final String heroTag;

  const LearnTopicDetailScreen({
    super.key,
    required this.topic,
    required this.heroTag,
  });

  @override
  State<LearnTopicDetailScreen> createState() => _LearnTopicDetailScreenState();
}

class _LearnTopicDetailScreenState extends State<LearnTopicDetailScreen> {
  LearnArticleFilter _selectedFilter = LearnArticleFilter.all;

  List<LearnArticleItem> get _filteredArticles {
    if (_selectedFilter == LearnArticleFilter.all) {
      return widget.topic.articles;
    }
    return widget.topic.articles
        .where((a) => a.category == _selectedFilter)
        .toList();
  }

  void _openArticleSheet(LearnArticleItem article) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
                    '${article.category.label} · ${article.readTime}',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  article.title,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkGreen,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  article.body,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textDark,
                    height: 1.55,
                  ),
                ),
                if (widget.topic.fullGuideBuilder != null) ...[
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: widget.topic.fullGuideBuilder!,
                          ),
                        );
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
                        'Explore full ${widget.topic.title} guide',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topic = widget.topic;
    final articles = _filteredArticles;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.creamWhite,
        body: SyncoFloralBackground(
          child: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.only(bottom: 24 + bottomPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Header
                  AppHeader(
                    title: topic.title,
                    onLeftTap: () => Navigator.of(context).pop(),
                  ),

                  // 2. Small Hero Banner in topic's color
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            topic.backgroundColor,
                            Color.lerp(topic.backgroundColor, Colors.white, 0.4)!,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.shadowColor,
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Hero(
                            tag: widget.heroTag,
                            child: Container(
                              width: 56,
                              height: 56,
                              decoration: const BoxDecoration(
                                color: AppColors.pureWhite,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                topic.icon,
                                size: 28,
                                color: topic.accentColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  topic.subtitle,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: topic.accentColor,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  topic.heroDescription,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: AppColors.textDark,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 3. Filter Chips (All, Basics, Tips, Myths, Doctor advice)
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: LearnArticleFilter.values.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final filter = LearnArticleFilter.values[index];
                        final selected = filter == _selectedFilter;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedFilter = filter),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 40,
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.accentPink
                                  : AppColors.paleGreenCard,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              filter.label,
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
                  const SizedBox(height: 18),

                  // 4. Articles Section
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: LearnSectionHeader(title: 'Articles'),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: articles.isEmpty
                        ? Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppColors.pureWhite,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Text(
                              'No articles in this filter yet.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 13.5,
                                color: AppColors.textMedium,
                              ),
                            ),
                          )
                        : Column(
                            children: articles
                                .map(
                                  (a) => ArticleCard(
                                    icon: a.icon,
                                    iconColor: topic.accentColor,
                                    iconBgColor: topic.backgroundColor,
                                    title: a.title,
                                    description: a.description,
                                    readTime: a.readTime,
                                    onTap: () => _openArticleSheet(a),
                                  ),
                                )
                                .toList(),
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
