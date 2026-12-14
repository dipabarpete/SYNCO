import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/onboarding_provider.dart';
import '../widgets/onboarding_screen_layout.dart';
import 'onboarding_basic_info_screen.dart';

class UserRegistrationScreen extends ConsumerStatefulWidget {
  const UserRegistrationScreen({super.key});

  @override
  ConsumerState<UserRegistrationScreen> createState() =>
      _UserRegistrationScreenState();
}

class _UserRegistrationScreenState
    extends ConsumerState<UserRegistrationScreen> {
  static final RegExp _indianPhoneRegex = RegExp(r'^[6-9]\d{9}$');
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;

  bool _nameTouched = false;
  bool _phoneTouched = false;
  bool _emailTouched = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(onboardingProvider);
    final authState = ref.read(authNotifierProvider);
    final initialName = state.userName.isNotEmpty
        ? state.userName
        : (authState.userProfile?.username ?? '');
    final initialPhone = state.phoneNumber.isNotEmpty
        ? state.phoneNumber
        : (authState.userProfile?.phone ?? authState.user?.phone ?? '');
    final initialEmail = state.email.isNotEmpty
        ? state.email
        : (authState.userProfile?.email ?? authState.user?.email ?? '');

    _nameController = TextEditingController(
      text: initialName == 'SYNCO User' || initialName == 'User'
          ? ''
          : initialName,
    );
    _phoneController = TextEditingController(text: initialPhone);
    _emailController = TextEditingController(text: initialEmail);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  bool get _isNameValid => _nameController.text.trim().isNotEmpty;
  bool get _isPhoneValid =>
      _indianPhoneRegex.hasMatch(_phoneController.text.trim());
  bool get _isEmailValid => _emailRegex.hasMatch(_emailController.text.trim());

  bool get _isFormValid => _isNameValid && _isPhoneValid && _isEmailValid;

  String? get _nameError {
    if (!_nameTouched) return null;
    if (!_isNameValid) return 'Please enter your full name';
    return null;
  }

  String? get _phoneError {
    if (!_phoneTouched) return null;
    if (!_isPhoneValid) return 'Enter a valid 10-digit Indian mobile number';
    return null;
  }

  String? get _emailError {
    if (!_emailTouched) return null;
    if (!_isEmailValid) return 'Enter a valid email address';
    return null;
  }

  void _onContinuePressed() {
    setState(() {
      _nameTouched = true;
      _phoneTouched = true;
      _emailTouched = true;
    });
    if (!_isFormValid) return;

    final notifier = ref.read(onboardingProvider.notifier);
    notifier.setName(_nameController.text);
    notifier.setPhoneNumber(_phoneController.text);
    notifier.setEmail(_emailController.text);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const OnboardingBasicInfoScreen(),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    required String labelText,
    required IconData icon,
    String? errorText,
    String? prefixText,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.borderGrey),
    );
    return InputDecoration(
      hintText: hintText,
      labelText: labelText,
      errorText: errorText,
      prefixText: prefixText,
      prefixIcon: Icon(icon, color: AppColors.softPurple),
      filled: true,
      fillColor: AppColors.pureWhite,
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.softPurple, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.deepRose, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.deepRose, width: 1.8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScreenLayout(
      currentStep: 1,
      totalSteps: 12,
      onBackTap: Navigator.canPop(context) ? () => Navigator.pop(context) : null,
      bottomButton: SizedBox(
        width: double.infinity,
        height: 54,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: _isFormValid ? AppColors.primaryGradient : null,
            color: _isFormValid ? null : AppColors.softLavender,
          ),
          child: ElevatedButton(
            onPressed: _isFormValid ? _onContinuePressed : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: Text(
              'Continue',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: _isFormValid ? Colors.white : AppColors.textLight,
              ),
            ),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Create your profile',
            style: GoogleFonts.outfit(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Share a few details so we can personalize your SYNCO experience.',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textMedium,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
            decoration: _inputDecoration(
              hintText: 'Full name',
              labelText: 'Full name',
              icon: Icons.person_outline_rounded,
              errorText: _nameError,
            ),
            onChanged: (value) {
              ref.read(onboardingProvider.notifier).setName(value);
              setState(() => _nameTouched = true);
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
            decoration: _inputDecoration(
              hintText: '10-digit mobile number',
              labelText: 'Phone number',
              icon: Icons.phone_android_rounded,
              prefixText: '+91 ',
              errorText: _phoneError,
            ),
            onChanged: (value) {
              ref.read(onboardingProvider.notifier).setPhoneNumber(value);
              setState(() => _phoneTouched = true);
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
            decoration: _inputDecoration(
              hintText: 'Email address',
              labelText: 'Email',
              icon: Icons.email_outlined,
              errorText: _emailError,
            ),
            onChanged: (value) {
              ref.read(onboardingProvider.notifier).setEmail(value);
              setState(() => _emailTouched = true);
            },
          ),
        ],
      ),
    );
  }
}
