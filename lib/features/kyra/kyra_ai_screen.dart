import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hersync/models/cycle_data.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/synco_ui.dart';
import '../../models/kyra_message.dart';
import '../../providers/app_providers.dart';

/// Opens Kyra AI from the top, growing out of the flower button while the
/// flower rotates, sliding down to ~58% screen height with a bottom drag handle.
/// Closes on X, swipe up, back button, or outside tap, reversing into the flower.
Future<void> showKyraTopPanel(BuildContext context) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close Kyra',
    barrierColor: Colors.black.withValues(alpha: 0.42),
    transitionDuration: const Duration(milliseconds: 520),
    pageBuilder: (ctx, anim, secondaryAnim) => const SizedBox.shrink(),
    transitionBuilder: (ctx, anim, secondaryAnim, child) {
      final curved = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final media = MediaQuery.of(ctx);
      final maxAvail = media.size.height - media.viewInsets.bottom - 32;
      final panelHeight = (media.size.height * 0.58).clamp(320.0, maxAvail);

      return SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: Material(
            color: Colors.transparent,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Transform.scale(
                  scale: 0.18 + 0.82 * curved.value,
                  alignment: const Alignment(0.65, -0.95),
                  child: Opacity(
                    opacity: curved.value.clamp(0.0, 1.0),
                    child: GestureDetector(
                      onVerticalDragEnd: (details) {
                        if ((details.primaryVelocity ?? 0) < -250) {
                          Navigator.of(ctx).maybePop();
                        }
                      },
                      child: Container(
                        width: media.size.width,
                        height: panelHeight,
                        decoration: const BoxDecoration(
                          color: AppColors.creamWhite,
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(28),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.shadowColorDark,
                              blurRadius: 24,
                              offset: Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(28),
                          ),
                          child: Column(
                            children: [
                              const Expanded(
                                child: KyraAiScreen(isBottomSheet: true),
                              ),
                              // Bottom drag handle
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 4,
                                  bottom: 10,
                                ),
                                child: Container(
                                  width: 44,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: AppColors.textDark.withValues(
                                      alpha: 0.25,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Rotating flower accent at top-right origin while growing/closing
                if (curved.value < 0.98)
                  Positioned(
                    top: 10,
                    right: 68,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: (1.0 - curved.value).clamp(0.0, 1.0),
                        child: Transform.rotate(
                          angle: curved.value * 2 * math.pi,
                          child: Image.asset(
                            'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
                            width: 44,
                            height: 44,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class KyraAiScreen extends ConsumerStatefulWidget {
  final bool isBottomSheet;

  const KyraAiScreen({super.key, this.isBottomSheet = false});

  @override
  ConsumerState<KyraAiScreen> createState() => _KyraAiScreenState();
}

class _KyraAiScreenState extends ConsumerState<KyraAiScreen>
    with WidgetsBindingObserver {
  static const String _voiceLocalePrefKey = 'kyra_voice_locale';
  static const String _localeEn = 'en_IN';
  // hi_IN gives the best recognition accuracy for Hinglish (Hindi + English words).
  static const String _localeHi = 'hi_IN';

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final SpeechToText _speech = SpeechToText();

  bool _isListeningVoice = false;
  bool _speechInitialized = false;
  List<LocaleName> _availableLocales = const [];
  String _selectedLocaleId = _localeEn;
  String _speechBaseText = '';
  bool _hasText = false;
  double _lastBottomInset = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _textController.addListener(_onTextChanged);
    _loadSavedVoiceLocale();
  }

  Future<void> _loadSavedVoiceLocale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_voiceLocalePrefKey);
      if (!mounted) return;
      if (saved == _localeHi || saved == _localeEn) {
        setState(() => _selectedLocaleId = saved!);
        return;
      }
      final deviceLang =
          View.of(context).platformDispatcher.locale.languageCode.toLowerCase();
      setState(() {
        _selectedLocaleId = deviceLang == 'hi' ? _localeHi : _localeEn;
      });
    } catch (_) {
      // Safe fallback to English when SharedPreferences is unavailable (e.g. tests).
    }
  }

  Future<void> _persistVoiceLocale(String localeId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_voiceLocalePrefKey, localeId);
    } catch (_) {}
  }

  Future<void> _toggleVoiceLanguage() async {
    final nextLocale =
        _selectedLocaleId == _localeHi ? _localeEn : _localeHi;
    setState(() => _selectedLocaleId = nextLocale);
    await _persistVoiceLocale(nextLocale);

    if (_isListeningVoice) {
      await _stopListening();
      await _startListening();
    }
  }

  Future<String?> _resolveListeningLocale() async {
    if (_availableLocales.isEmpty) {
      _availableLocales = await _speech.locales();
    }
    String normalize(String id) => id.replaceAll('-', '_').toLowerCase();

    if (_selectedLocaleId == _localeHi) {
      final exact = _availableLocales.where(
        (l) => normalize(l.localeId) == 'hi_in',
      );
      if (exact.isNotEmpty) return exact.first.localeId;

      final anyHindi = _availableLocales.where(
        (l) => normalize(l.localeId).startsWith('hi'),
      );
      if (anyHindi.isNotEmpty) return anyHindi.first.localeId;

      if (_availableLocales.isNotEmpty) {
        _showVoiceMessage(
          'Hindi voice is not installed on this phone. Please add it in Google app settings.',
        );
        return null;
      }
      return _localeHi;
    }

    final exactEn = _availableLocales.where(
      (l) => normalize(l.localeId) == 'en_in',
    );
    if (exactEn.isNotEmpty) return exactEn.first.localeId;
    final anyEn = _availableLocales.where(
      (l) => normalize(l.localeId).startsWith('en'),
    );
    if (anyEn.isNotEmpty) return anyEn.first.localeId;
    return _localeEn;
  }

  Future<void> _toggleListening() async {
    if (_isListeningVoice) {
      await _stopListening();
    } else {
      await _startListening();
    }
  }

  Future<void> _startListening() async {
    if (ref.read(kyraIsGeneratingProvider)) return;

    try {
      if (!_speechInitialized) {
        final ready = await _speech.initialize(
          onStatus: _onSpeechStatus,
          onError: _onSpeechError,
        );
        if (!mounted) return;
        if (!ready) {
          setState(() => _isListeningVoice = false);
          _showVoiceMessage(
            'Microphone permission is needed to use voice input.',
          );
          return;
        }
        _speechInitialized = true;
        _availableLocales = await _speech.locales();
      }

      final localeId = await _resolveListeningLocale();
      if (!mounted || localeId == null) {
        if (mounted) setState(() => _isListeningVoice = false);
        return;
      }

      _speechBaseText = _textController.text.trimRight();
      setState(() => _isListeningVoice = true);

      await _speech.listen(
        onResult: _onSpeechResult,
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isListeningVoice = false);
      _showVoiceMessage('Could not start voice input. Please try again.');
    }
  }

  Future<void> _stopListening() async {
    try {
      await _speech.stop();
    } catch (_) {}
    if (mounted && _isListeningVoice) {
      setState(() => _isListeningVoice = false);
    }
  }

  void _onSpeechResult(SpeechRecognitionResult result) {
    if (!mounted) return;
    final spoken = result.recognizedWords.trim();
    if (spoken.isEmpty) return;

    final combined =
        _speechBaseText.isEmpty ? spoken : '$_speechBaseText $spoken';
    _textController.value = TextEditingValue(
      text: combined,
      selection: TextSelection.collapsed(offset: combined.length),
    );
    if (result.finalResult && _isListeningVoice) {
      setState(() => _isListeningVoice = false);
    }
  }

  void _onSpeechStatus(String status) {
    if (!mounted) return;
    if (status == 'done' || status == 'notListening') {
      if (_isListeningVoice) {
        setState(() => _isListeningVoice = false);
      }
    }
  }

  void _onSpeechError(SpeechRecognitionError error) {
    if (!mounted) return;
    setState(() => _isListeningVoice = false);
    final code = error.errorMsg.toLowerCase();
    final String friendly;
    if (code.contains('permission')) {
      friendly = 'Microphone permission denied. Please allow mic access in settings.';
    } else if (code.contains('no_match') || code.contains('timeout')) {
      friendly = 'No speech detected. Please try speaking again.';
    } else if (code.contains('busy')) {
      friendly = 'Voice input is busy. Please try again in a moment.';
    } else if (code.contains('network')) {
      friendly = 'No network connection for voice recognition.';
    } else {
      friendly = 'Could not recognize speech. Please try again.';
    }
    _showVoiceMessage(friendly);
  }

  void _showVoiceMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 3),
        ),
      );
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!mounted) return;
    final bottomInset = View.of(context).viewInsets.bottom;
    if (bottomInset > _lastBottomInset) {
      _scrollToBottom();
    }
    _lastBottomInset = bottomInset;
  }

  void _onTextChanged() {
    final nonEmpty = _textController.text.trim().isNotEmpty;
    if (nonEmpty != _hasText) {
      setState(() => _hasText = nonEmpty);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _scrollController.dispose();
    _speech.stop();
    _speech.cancel();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(kyraMessagesProvider);
    final isGenerating = ref.watch(kyraIsGeneratingProvider);
    final health = ref.watch(healthMetricsProvider);
    final cycle = ref.watch(cycleDataProvider);
    final canSend = _hasText && !isGenerating;

    _scrollToBottom();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: !widget.isBottomSheet,
        backgroundColor: AppColors.creamWhite,
        body: SyncoFloralBackground(
          showFlowers: false,
          child: SafeArea(
            top: !widget.isBottomSheet,
            bottom: false,
            child: Column(
              children: [
                // 1. Clean Single-Row Header (64 px under SafeArea)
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
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (!widget.isBottomSheet)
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
                      const SizedBox(width: 2),
                      _AnimatedKyraFlowerBadge(
                        size: 40,
                        isThinking: isGenerating,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Kyra',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'More options',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        color: AppColors.pureWhite,
                        elevation: 4,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: const BorderSide(color: AppColors.borderGrey),
                        ),
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          color: AppColors.textDark,
                          size: 22,
                        ),
                        onSelected: (value) {
                          if (value == 'clear') {
                            ref
                                .read(kyraMessagesProvider.notifier)
                                .clearChatHistory();
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem<String>(
                            value: 'clear',
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: AppColors.accentCoral,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Clear chat',
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.accentCoral,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (widget.isBottomSheet)
                        IconButton(
                          tooltip: 'Close',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.textDark,
                            size: 20,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                    ],
                  ),
                ),

                // 2. Context Strip: Phase (pink) & Health Score (olive)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _ContextPastelChip(
                          icon: Icons.spa_outlined,
                          label:
                              '${cycle.currentPhase.displayName} · Day ${cycle.currentDayOfCycle}',
                          bgColor: AppColors.babyPink,
                          iconColor: AppColors.accentPink,
                        ),
                        const SizedBox(width: 8),
                        _ContextPastelChip(
                          icon: Icons.favorite_border_rounded,
                          label: 'Score ${health.calculatedScore}/100',
                          bgColor: AppColors.paleGreenCard,
                          iconColor: AppColors.accentOlive,
                        ),
                      ],
                    ),
                  ),
                ),

                // 3. Chat Messages or Empty State
                Expanded(
                  child: messages.isEmpty && !isGenerating
                      ? _buildEmptyState()
                      : ListView.builder(
                          controller: _scrollController,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                          itemCount: messages.length + (isGenerating ? 1 : 0),
                          itemBuilder: (ctx, i) {
                            if (i < messages.length) {
                              final current = messages[i];
                              String? previousUserText;
                              for (int j = i - 1; j >= 0; j--) {
                                if (messages[j].sender == KyraSender.user) {
                                  previousUserText = messages[j].text;
                                  break;
                                }
                              }
                              final nextSender = i + 1 < messages.length
                                  ? messages[i + 1].sender
                                  : (isGenerating ? KyraSender.kyra : null);
                              final spacing = nextSender == current.sender
                                  ? 8.0
                                  : 16.0;
                              return _AnimatedChatBubble(
                                key: ValueKey(
                                  '${current.sender.name}_$i',
                                ),
                                child: _buildMessageBubble(
                                  current,
                                  retryUserText: previousUserText,
                                  bottomSpacing: spacing,
                                ),
                              );
                            }
                            return _AnimatedChatBubble(
                              key: const ValueKey('kyra_typing'),
                              child: _buildKyraLoadingBubble(),
                            );
                          },
                        ),
                ),

                // 4. Bottom Chips & Input Pill on Cream Page Background
                SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (messages.isNotEmpty && !isGenerating) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 40,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: _suggestedPrompts.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, index) =>
                                _buildPromptChip(_suggestedPrompts[index]),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ] else
                        const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 56),
                          padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: AppColors.borderGrey.withValues(
                                alpha: 0.75,
                              ),
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: AppColors.shadowColor,
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: 'Attach report',
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 44,
                                ),
                                onPressed: () =>
                                    _showLabReportScanModal(context),
                                icon: const Icon(
                                  Icons.document_scanner_outlined,
                                  size: 24,
                                  color: AppColors.darkGreen,
                                ),
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _textController,
                                  minLines: 1,
                                  maxLines: 4,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    height: 1.5,
                                    color: AppColors.textDark,
                                  ).copyWith(
                                    fontFamilyFallback: const [
                                      'Noto Sans Devanagari',
                                      'sans-serif',
                                    ],
                                  ),
                                  decoration: InputDecoration(
                                    hintText: isGenerating
                                        ? 'Kyra is thinking...'
                                        : _isListeningVoice
                                            ? (_selectedLocaleId == _localeHi
                                                ? 'Listening in Hindi...'
                                                : 'Listening in English...')
                                            : 'Ask Kyra anything...',
                                    hintMaxLines: 1,
                                    hintStyle: GoogleFonts.inter(
                                      fontSize: 13,
                                      color: _isListeningVoice
                                          ? AppColors.accentPink
                                          : AppColors.textLight,
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 12,
                                    ),
                                  ),
                                  onSubmitted: (text) => _sendMessage(text),
                                ),
                              ),
                              Semantics(
                                button: true,
                                label: 'Switch voice language',
                                child: InkWell(
                                  onTap: isGenerating
                                      ? null
                                      : _toggleVoiceLanguage,
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minWidth: 44,
                                      minHeight: 44,
                                    ),
                                    alignment: Alignment.center,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.paleGreenCard,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: AppColors.borderGrey,
                                        ),
                                      ),
                                      child: Text(
                                        _selectedLocaleId == _localeHi
                                            ? 'हिं'
                                            : 'EN',
                                        style: GoogleFonts.inter(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.darkGreen,
                                        ).copyWith(
                                          fontFamilyFallback: const [
                                            'Noto Sans Devanagari',
                                            'sans-serif',
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              _MicPulseButton(
                                isListening: _isListeningVoice,
                                enabled: !isGenerating,
                                onTap: _toggleListening,
                              ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: canSend
                                    ? () => _sendMessage(_textController.text)
                                    : null,
                                child: AnimatedScale(
                                  scale: canSend ? 1.0 : 0.94,
                                  duration: const Duration(milliseconds: 150),
                                  curve: Curves.easeOut,
                                  child: AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 150),
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: canSend
                                          ? AppColors.accentPink
                                          : AppColors.babyPink,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.arrow_upward_rounded,
                                      color: canSend
                                          ? Colors.white
                                          : AppColors.accentPink
                                              .withValues(alpha: 0.55),
                                      size: 20,
                                    ),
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
    );
  }

  static const List<String> _suggestedPrompts = [
    'Analyze my lab report',
    'PCOS diet recommendations',
    'Why am I tired today?',
    'Cycle Summary & Insights',
  ];

  Widget _buildEmptyState() {
    const starterQuestions = [
      'What does my latest lab report say?',
      'What foods support my current cycle phase?',
      'Why might my energy feel lower today?',
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _KyraFlowerBadge(size: 64),
            const SizedBox(height: 14),
            Text(
              'Ask Kyra anything on your mind.',
              textAlign: TextAlign.center,
              style: GoogleFonts.playfairDisplay(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Answers are grounded to your confirmed lab reports and cycle data.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppColors.textMedium,
              ),
            ),
            const SizedBox(height: 18),
            ...starterQuestions.map(
              (q) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: () => _sendMessage(q),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.borderGrey),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              q,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textDark,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: AppColors.accentPink,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKyraLoadingBubble() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _KyraFlowerBadge(size: 32),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.paleGreenCard,
              borderRadius: BorderRadius.circular(22).copyWith(
                bottomLeft: const Radius.circular(6),
              ),
              border: Border.all(color: AppColors.borderGrey),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.shadowColor,
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: const _KyraTypingIndicator(),
          ),
        ],
      ),
    );
  }

  static bool _isTechnicalOrErrorMessage(KyraMessage msg) {
    if (msg.sender != KyraSender.kyra) return false;
    if (msg.id.startsWith('k_cfg_') ||
        msg.id.startsWith('k_api_') ||
        msg.id.startsWith('k_error_')) {
      return true;
    }
    final lower = msg.text.toLowerCase();
    return lower.contains('secrets.json') ||
        lower.contains('api key') ||
        lower.contains('gemini_api_key') ||
        lower.contains('dart-define') ||
        lower.contains('socketexception') ||
        lower.contains('status code');
  }

  Widget _buildMessageBubble(
    KyraMessage msg, {
    String? retryUserText,
    double bottomSpacing = 16,
  }) {
    final isKyra = msg.sender == KyraSender.kyra;
    final isGenerating = ref.watch(kyraIsGeneratingProvider);
    final isError = _isTechnicalOrErrorMessage(msg);
    if (isError) {
      debugPrint('Kyra error (${msg.id}): ${msg.text}');
    }
    final displayText = isError
        ? 'I am having a little trouble connecting right now. Please try again in a moment.'
        : msg.text;

    return Container(
      margin: EdgeInsets.only(bottom: bottomSpacing),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isKyra ? MainAxisAlignment.start : MainAxisAlignment.end,
        children: [
          if (isKyra) ...[
            const _KyraFlowerBadge(size: 32),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isKyra ? CrossAxisAlignment.start : CrossAxisAlignment.end,
              children: [
                Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.76,
                  ),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isKyra
                        ? AppColors.paleGreenCard
                        : AppColors.babyPink,
                    borderRadius: BorderRadius.circular(22).copyWith(
                      bottomLeft: isKyra
                          ? const Radius.circular(6)
                          : const Radius.circular(22),
                      bottomRight: !isKyra
                          ? const Radius.circular(6)
                          : const Radius.circular(22),
                    ),
                    border: Border.all(
                      color: isKyra
                          ? AppColors.borderGrey
                          : AppColors.blushPinkLight,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.shadowColor,
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: isKyra
                      ? _KyraRichText(text: displayText)
                      : Text(
                          displayText,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            color: AppColors.textDark,
                            height: 1.55,
                          ).copyWith(
                            fontFamilyFallback: const [
                              'Noto Sans Devanagari',
                              'sans-serif',
                            ],
                          ),
                        ),
                ),

                // Friendly retry button for error states
                if (isError &&
                    retryUserText != null &&
                    retryUserText.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: isGenerating
                        ? null
                        : () => _sendMessage(retryUserText),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppColors.accentPink.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.refresh_rounded,
                            size: 14,
                            color: AppColors.accentPink,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Try again',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.darkGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                // Optional Lab Report Analysis Card
                if (msg.labReportInsight != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.borderGrey),
                    ),
                    child: Text(
                      msg.labReportInsight!,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textDark,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],

                // Optional Food Suggestion Card
                if (msg.foodRecommendation != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF4E8),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.accentOrange.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      msg.foodRecommendation!,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textDark,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],

                // Action Prompt Buttons
                if (msg.actionButtons != null) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: msg.actionButtons!
                        .map(
                          (btnText) => GestureDetector(
                            onTap: isGenerating
                                ? null
                                : () => _sendMessage(btnText),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.pureWhite,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: AppColors.borderGrey),
                              ),
                              child: Text(
                                btnText,
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: AppColors.darkGreen,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPromptChip(String text) {
    final isGenerating = ref.watch(kyraIsGeneratingProvider);
    return GestureDetector(
      onTap: isGenerating ? null : () => _sendMessage(text),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.pureWhite.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppColors.borderGrey.withValues(alpha: 0.7),
          ),
        ),
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textDark,
          ),
        ),
      ),
    );
  }

  void _sendMessage(String text) {
    if (text.trim().isEmpty) return;
    if (ref.read(kyraIsGeneratingProvider)) return;
    if (_isListeningVoice) {
      _stopListening();
    }
    ref.read(kyraMessagesProvider.notifier).sendMessage(text.trim());
    _textController.clear();
  }

  void _showLabReportScanModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.creamWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.document_scanner_outlined,
                size: 44,
                color: AppColors.accentPink,
              ),
              const SizedBox(height: 12),
              Text(
                'Lab Report AI Scanner',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkGreen,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Upload or scan your blood panel, thyroid report, or PCOS test for instant AI interpretation.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textMedium,
                ),
              ),
              const SizedBox(height: 18),
              SyncoPillButton(
                label: 'Analyze Uploaded Lab Report',
                onPressed: () {
                  Navigator.pop(ctx);
                  _sendMessage(
                    'Kyra, analyze my uploaded blood test lab report.',
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedKyraFlowerBadge extends StatefulWidget {
  final double size;
  final bool isThinking;

  const _AnimatedKyraFlowerBadge({
    required this.size,
    required this.isThinking,
  });

  @override
  State<_AnimatedKyraFlowerBadge> createState() =>
      _AnimatedKyraFlowerBadgeState();
}

class _AnimatedKyraFlowerBadgeState extends State<_AnimatedKyraFlowerBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _idleScale;
  late final Animation<double> _idleTurns;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.isThinking
          ? const Duration(milliseconds: 2000)
          : const Duration(milliseconds: 8000),
    );

    // 8s idle loop: Pop (700ms) -> Rest (2.5s) -> Spin (1.4s) -> Rest (3.4s)
    _idleScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.18)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 350,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.18, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 350,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 7300,
      ),
    ]).animate(_controller);

    _idleTurns = TweenSequence<double>([
      TweenSequenceItem(
        tween: ConstantTween<double>(0.0),
        weight: 3200,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 1400,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(0.0),
        weight: 3400,
      ),
    ]).animate(_controller);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationState();
  }

  @override
  void didUpdateWidget(covariant _AnimatedKyraFlowerBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isThinking != widget.isThinking) {
      _controller.duration = widget.isThinking
          ? const Duration(milliseconds: 2000)
          : const Duration(milliseconds: 8000);
      _syncAnimationState(restart: true);
    }
  }

  void _syncAnimationState({bool restart = false}) {
    final disableAnims =
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled;
    if (disableAnims) {
      _controller.stop();
      _controller.value = 0;
      return;
    }
    if (restart || !_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final flower = Image.asset(
      'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        Icons.local_florist_rounded,
        color: AppColors.accentPink,
        size: widget.size * 0.55,
      ),
    );

    return Container(
      width: widget.size,
      height: widget.size,
      padding: EdgeInsets.all(widget.size * 0.14),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.blushPinkLight.withValues(alpha: 0.7),
        ),
      ),
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final double scale =
                widget.isThinking ? 1.0 : _idleScale.value;
            final double turns =
                widget.isThinking ? _controller.value : _idleTurns.value;
            return Transform.scale(
              scale: scale,
              child: Transform.rotate(
                angle: turns * 2 * math.pi,
                child: child,
              ),
            );
          },
          child: flower,
        ),
      ),
    );
  }
}

class _KyraFlowerBadge extends StatelessWidget {
  final double size;

  const _KyraFlowerBadge({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.blushPinkLight.withValues(alpha: 0.7),
        ),
      ),
      child: Image.asset(
        'assets/flowers/Hand-Drawn Pink Crayon Flower.png',
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Icon(
          Icons.local_florist_rounded,
          color: AppColors.accentPink,
          size: size * 0.55,
        ),
      ),
    );
  }
}

class _KyraRichText extends StatelessWidget {
  final String text;

  const _KyraRichText({required this.text});

  static final RegExp _headingRegex = RegExp(r'^\s{0,3}#{1,6}\s*(.*)$');
  static final RegExp _bulletRegex = RegExp(r'^\s*[-*•]\s+(.*)$');
  static final RegExp _numberedRegex = RegExp(r'^\s*(\d+\.)\s+(.*)$');
  static final RegExp _markerOnlyRegex = RegExp(r'^\s*([*#`_-]+)\s*$');
  static final RegExp _tokenRegex = RegExp(
    r'\*\*\*(.+?)\*\*\*|\*\*(.+?)\*\*|\*(.+?)\*|_(.+?)_|`([^`]+?)`',
  );

  List<TextSpan> _parseInline(String raw, TextStyle baseStyle) {
    // Strip unclosed trailing markdown markers during streaming.
    var cleaned = raw.replaceAll(RegExp(r'(\*\*|\*|_|`)+$'), '');
    final spans = <TextSpan>[];
    var cursor = 0;

    for (final match in _tokenRegex.allMatches(cleaned)) {
      if (match.start > cursor) {
        final plain = cleaned
            .substring(cursor, match.start)
            .replaceAll(RegExp(r'[*#`]'), '');
        if (plain.isNotEmpty) {
          spans.add(TextSpan(text: plain, style: baseStyle));
        }
      }

      if (match.group(1) != null) {
        spans.add(
          TextSpan(
            text: match.group(1)!.replaceAll(RegExp(r'[*#`]'), ''),
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              fontStyle: FontStyle.italic,
              color: AppColors.textDark,
            ),
          ),
        );
      } else if (match.group(2) != null) {
        spans.add(
          TextSpan(
            text: match.group(2)!.replaceAll(RegExp(r'[*#`]'), ''),
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        );
      } else if (match.group(3) != null || match.group(4) != null) {
        final italicText = (match.group(3) ?? match.group(4)!)
            .replaceAll(RegExp(r'[*#`]'), '');
        spans.add(
          TextSpan(
            text: italicText,
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (match.group(5) != null) {
        spans.add(
          TextSpan(
            text: match.group(5)!.replaceAll(RegExp(r'[*#`]'), ''),
            style: baseStyle.copyWith(fontWeight: FontWeight.w600),
          ),
        );
      }
      cursor = match.end;
    }

    if (cursor < cleaned.length) {
      final tail =
          cleaned.substring(cursor).replaceAll(RegExp(r'[*#`]'), '');
      if (tail.isNotEmpty) {
        spans.add(TextSpan(text: tail, style: baseStyle));
      }
    }

    if (spans.isEmpty) {
      spans.add(
        TextSpan(
          text: cleaned.replaceAll(RegExp(r'[*#`]'), ''),
          style: baseStyle,
        ),
      );
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = GoogleFonts.inter(
      fontSize: 13.5,
      color: AppColors.textDark,
      height: 1.55,
    ).copyWith(
      fontFamilyFallback: const ['Noto Sans Devanagari', 'sans-serif'],
    );
    final headingStyle = GoogleFonts.playfairDisplay(
      fontSize: 15.5,
      fontWeight: FontWeight.w700,
      color: AppColors.darkGreen,
      height: 1.4,
    ).copyWith(
      fontFamilyFallback: const ['Noto Sans Devanagari', 'sans-serif'],
    );

    final lines = text.replaceAll('\r\n', '\n').split('\n');
    final children = <Widget>[];

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trim().isEmpty || _markerOnlyRegex.hasMatch(line)) {
        if (line.trim().isEmpty && children.isNotEmpty) {
          children.add(const SizedBox(height: 8));
        }
        continue;
      }

      final headingMatch = _headingRegex.firstMatch(line);
      if (headingMatch != null) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 3),
            child: SelectableText.rich(
              TextSpan(
                children: _parseInline(headingMatch.group(1)!, headingStyle),
              ),
            ),
          ),
        );
        continue;
      }

      final bulletMatch = _bulletRegex.firstMatch(line);
      if (bulletMatch != null) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 7, right: 8),
                  child: Container(
                    width: 5.5,
                    height: 5.5,
                    decoration: const BoxDecoration(
                      color: AppColors.accentPink,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: SelectableText.rich(
                    TextSpan(
                      children: _parseInline(bulletMatch.group(1)!, baseStyle),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      final numMatch = _numberedRegex.firstMatch(line);
      if (numMatch != null) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    numMatch.group(1)!,
                    style: baseStyle.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Expanded(
                  child: SelectableText.rich(
                    TextSpan(
                      children: _parseInline(numMatch.group(2)!, baseStyle),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: SelectableText.rich(
            TextSpan(children: _parseInline(line, baseStyle)),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }
}

class _ContextPastelChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color iconColor;

  const _ContextPastelChip({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: iconColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: iconColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedChatBubble extends StatelessWidget {
  final Widget child;

  const _AnimatedChatBubble({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1.0 - t) * 8),
          child: c,
        ),
      ),
      child: child,
    );
  }
}

class _KyraTypingIndicator extends StatefulWidget {
  const _KyraTypingIndicator();

  @override
  State<_KyraTypingIndicator> createState() => _KyraTypingIndicatorState();
}

class _KyraTypingIndicatorState extends State<_KyraTypingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Kyra is thinking',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.darkGreen,
              ),
            ),
            const SizedBox(width: 6),
            Row(
              children: List.generate(3, (index) {
                final delay = index * 0.2;
                final value =
                    math.sin((_controller.value * 2 * math.pi) - (delay * 2 * math.pi));
                final scale = 0.6 + (0.4 * ((value + 1) / 2));
                final opacity = 0.4 + (0.6 * ((value + 1) / 2));

                return Transform.scale(
                  scale: scale,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppColors.accentPink.withValues(alpha: opacity),
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              }),
            ),
          ],
        );
      },
    );
  }
}

class _MicPulseButton extends StatefulWidget {
  final bool isListening;
  final bool enabled;
  final VoidCallback onTap;

  const _MicPulseButton({
    required this.isListening,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_MicPulseButton> createState() => _MicPulseButtonState();
}

class _MicPulseButtonState extends State<_MicPulseButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isListening) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _MicPulseButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isListening && !oldWidget.isListening) {
      _pulseController.repeat(reverse: true);
    } else if (!widget.isListening && oldWidget.isListening) {
      _pulseController.stop();
      _pulseController.value = 0;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: widget.isListening ? 'Stop listening' : 'Voice input',
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: widget.enabled ? widget.onTap : null,
      icon: AnimatedBuilder(
        animation: _pulseController,
        builder: (context, child) {
          final scale =
              widget.isListening ? 1.0 + 0.14 * _pulseController.value : 1.0;
          return Transform.scale(
            scale: scale,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.isListening
                    ? AppColors.babyPink
                    : Colors.transparent,
              ),
              child: child,
            ),
          );
        },
        child: Icon(
          widget.isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
          color: widget.isListening ? AppColors.accentPink : AppColors.darkGreen,
          size: 20,
        ),
      ),
    );
  }
}
