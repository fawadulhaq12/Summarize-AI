import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../auth_form_validators.dart';
import '../providers/auth_provider.dart';

class SignupScreen extends ConsumerStatefulWidget {
  final String? initialEmail;

  const SignupScreen({super.key, this.initialEmail});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _agreedToTerms = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null && widget.initialEmail!.isNotEmpty) {
      _emailController.text = widget.initialEmail!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignup() async {
    if (!_formKey.currentState!.validate()) return;
    final nameText = _nameController.text.trim();
    final emailText = _emailController.text.trim();
    final passwordText = _passwordController.text;

    if (!_agreedToTerms) {
      context.showSnackBar(
        'Please agree to the Terms of Service to continue.',
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await ref
          .read(authNotifierProvider.notifier)
          .signUp(
            fullName: nameText,
            email: emailText.toLowerCase(),
            password: passwordText,
          );

      if (mounted) {
        context.showSnackBar(
          'Registration successful! Please sign in with your email and password.',
        );
        context.go(RoutePaths.login);
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar(e.toString(), isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isLoading = true);
    try {
      final providers = await ref
          .read(authNotifierProvider.notifier)
          .getAvailableOAuthProviders();
      if (providers['google'] != true) {
        if (mounted) {
          context.showSnackBar(
            'Google Sign-In is not enabled yet on the server. Please sign in with email and password.',
            isError: true,
          );
        }
        return;
      }

      await ref.read(authNotifierProvider.notifier).signInWithGoogle();
      if (mounted) {
        final currentUser = ref.read(authNotifierProvider).value;
        if (currentUser != null) {
          context.goNamed(RouteNames.home);
        }
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar(e.toString(), isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleAppleSignIn() async {
    setState(() => _isLoading = true);
    try {
      final providers = await ref
          .read(authNotifierProvider.notifier)
          .getAvailableOAuthProviders();
      if (providers['apple'] != true) {
        if (mounted) {
          context.showSnackBar(
            'Apple Sign-In is not configured yet. Please use Google or Email sign-in.',
            isError: true,
          );
        }
        return;
      }

      await ref.read(authNotifierProvider.notifier).signInWithApple();
      if (mounted) {
        final currentUser = ref.read(authNotifierProvider).value;
        if (currentUser != null) {
          context.goNamed(RouteNames.home);
        }
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar(e.toString(), isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xl,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUnfocus,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App Branding Logo
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: AppSpacing.roundedMd,
                        boxShadow: AppSpacing.buttonShadow,
                      ),
                      child: const Icon(
                        Icons.psychology_rounded,
                        color: Colors.white,
                        size: 38,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Heading & Subtitle
                  Text(
                    'Create Account',
                    style: AppTypography.of(
                      context,
                    ).headlineLarge!.copyWith(fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Join thousands of learners on RecallAI',
                    style: AppTypography.of(context).bodyMedium!.copyWith(
                      color: AppColors.of(context).textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Full Name Field
                  AppTextField(
                    label: 'Full Name',
                    hint: 'Enter your name',
                    controller: _nameController,
                    prefixIcon: Icon(
                      Icons.person_outline_rounded,
                      color: AppColors.of(context).textSecondary,
                      size: 20,
                    ),
                    validator: AuthFormValidators.name,
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Email Field
                  AppTextField(
                    label: 'Email',
                    hint: 'Enter your email',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    prefixIcon: Icon(
                      Icons.email_outlined,
                      color: AppColors.of(context).textSecondary,
                      size: 20,
                    ),
                    validator: AuthFormValidators.email,
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Password Field
                  AppTextField(
                    label: 'Password',
                    hint: 'Create a password',
                    controller: _passwordController,
                    isPassword: true,
                    prefixIcon: Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.of(context).textSecondary,
                      size: 20,
                    ),
                    validator: AuthFormValidators.newPassword,
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Confirm Password Field
                  AppTextField(
                    label: 'Confirm Password',
                    hint: 'Confirm your password',
                    controller: _confirmPasswordController,
                    revalidateWhen: _passwordController,
                    isPassword: true,
                    textInputAction: TextInputAction.done,
                    prefixIcon: Icon(
                      Icons.lock_clock_outlined,
                      color: AppColors.of(context).textSecondary,
                      size: 20,
                    ),
                    validator: (value) => AuthFormValidators.confirmPassword(
                      value,
                      _passwordController.text,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Terms Agreement Checkbox
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _agreedToTerms,
                          activeColor: AppColors.of(context).primaryAccent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          onChanged: (val) {
                            setState(() {
                              _agreedToTerms = val ?? false;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'By creating an account you agree to our Terms of Service and Privacy Policy',
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            color: AppColors.of(context).textSecondary,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Sign Up Button
                  AppButton(
                    label: 'Sign Up',
                    isLoading: _isLoading,
                    onPressed: _handleSignup,
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // "or continue with" Divider
                  Row(
                    children: [
                      Expanded(
                        child: Divider(color: AppColors.of(context).border),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: Text(
                          'or continue with',
                          style: AppTypography.of(context).labelSmall!.copyWith(
                            color: AppColors.of(context).textTertiary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(color: AppColors.of(context).border),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Social Auth Buttons Row
                  Row(
                    children: [
                      Expanded(
                        child: _SocialButton(
                          icon: Icons.g_mobiledata_rounded,
                          label: 'Google',
                          onTap: _handleGoogleSignIn,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: _SocialButton(
                          icon: Icons.apple_rounded,
                          label: 'Apple',
                          onTap: _handleAppleSignIn,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Already have an account? Sign In
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Already have an account? ',
                        style: AppTypography.of(context).bodyMedium!.copyWith(
                          color: AppColors.of(context).textSecondary,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => context.goNamed(RouteNames.login),
                        child: Text(
                          'Sign In',
                          style: AppTypography.of(context).titleSmall!.copyWith(
                            color: AppColors.of(context).primaryAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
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

class _SocialButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SocialButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.roundedMd,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.of(context).surface,
          borderRadius: AppSpacing.roundedMd,
          border: Border.all(color: AppColors.of(context).border, width: 1.2),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: AppColors.of(context).textPrimary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: AppTypography.of(context).titleSmall!.copyWith(
                  color: AppColors.of(context).textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
