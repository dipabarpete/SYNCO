import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/kyra_message.dart';
import '../../../providers/app_providers.dart';
import '../../kyra/kyra_ai_screen.dart';
import '../../kyra/lab_report_screen.dart';

class InlineKyraCard extends ConsumerStatefulWidget {
  final VoidCallback onClose;

  const InlineKyraCard({
    super.key,
    required this.onClose,
  });

  @override
  ConsumerState<InlineKyraCard> createState() => _InlineKyraCardState();
}

class _InlineKyraCardState extends ConsumerState<InlineKyraCard> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _hasAskedInSession = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_ensureVisibleOnFocus);
  }

  void _ensureVisibleOnFocus() {
    if (_focusNode.hasFocus && mounted) {
      Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted) {
          Scrollable.ensureVisible(
            context,
            duration: const Duration(milliseconds: 250),
            alignment: 0.2,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_ensureVisibleOnFocus);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _submitQuestion(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _controller.clear();
    setState(() => _hasAskedInSession = true);
    ref.read(kyraMessagesProvider.notifier).sendMessage(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(kyraMessagesProvider);
    final isGenerating = ref.watch(kyraIsGeneratingProvider);

    final latestKyraReply = messages
        .where((m) => m.sender == KyraSender.kyra)
        .lastOrNull
        ?.text;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.pureWhite,
            AppColors.blushPinkLight.withValues(alpha: 0.85),
            AppColors.accentPink,
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.accentPink.withValues(alpha: 0.45),
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top action row: History / Delete / Report actions + Close X
          Row(
            children: [
              IconButton(
                tooltip: 'Full chat history',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.history_rounded,
                  size: 19,
                  color: AppColors.textDark,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const KyraAiScreen()),
                  );
                },
              ),
              IconButton(
                tooltip: 'Clear chat history',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: AppColors.accentCoral,
                ),
                onPressed: () {
                  ref.read(kyraMessagesProvider.notifier).clearChatHistory();
                  setState(() => _hasAskedInSession = false);
                },
              ),
              IconButton(
                tooltip: 'Lab Report',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.description_outlined,
                  size: 19,
                  color: AppColors.textDark,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LabReportScreen()),
                  );
                },
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Close Kyra',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 22,
                  color: AppColors.textDark,
                ),
                onPressed: widget.onClose,
              ),
            ],
          ),

          if (!_hasAskedInSession) ...[
            Center(
              child: Image.asset(
                'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
                width: 52,
                height: 52,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.auto_awesome_rounded,
                  size: 40,
                  color: AppColors.accentPink,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Ask Kyra anything on your mind.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 14),
            _suggestedChip('When will my next period cycle be?'),
            const SizedBox(height: 8),
            _suggestedChip('Explain my latest lab report summary'),
            const SizedBox(height: 12),
          ] else ...[
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 210),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.pureWhite.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(18),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isGenerating && (latestKyraReply ?? '').isEmpty)
                      Row(
                        children: [
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.accentPink,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Kyra is thinking...',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.textMedium,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        latestKyraReply ?? '',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          color: AppColors.textDark,
                          height: 1.45,
                        ),
                      ),
                    if (isGenerating && (latestKyraReply ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const LinearProgressIndicator(
                        minHeight: 2,
                        color: AppColors.accentPink,
                        backgroundColor: AppColors.creamWhite,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _hasAskedInSession = false),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(48, 36),
                ),
                child: Text(
                  '← Ask another question',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],

          // Cream pill input + send button
          Container(
            padding: const EdgeInsets.only(left: 16, right: 6),
            decoration: BoxDecoration(
              color: AppColors.creamWhite,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.textDark, width: 1.0),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    enabled: !isGenerating,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      color: AppColors.textDark,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Ask me anything about yourself',
                      hintStyle: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textMedium,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onSubmitted: _submitQuestion,
                  ),
                ),
                IconButton(
                  tooltip: 'Send',
                  onPressed: isGenerating
                      ? null
                      : () => _submitQuestion(_controller.text),
                  icon: const Icon(
                    Icons.send_outlined,
                    size: 20,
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

  Widget _suggestedChip(String question) {
    return InkWell(
      onTap: () => _submitQuestion(question),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.pureWhite.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AppColors.textDark.withValues(alpha: 0.7),
            width: 0.9,
          ),
        ),
        child: Text(
          question,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.textDark,
          ),
        ),
      ),
    );
  }
}
