import 'package:flutter/foundation.dart';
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
import '../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(isPasswordRecoveryProvider)) {
        _showNewPasswordDialog();
      }
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final emailText = _emailController.text.trim();
    final passwordText = _passwordController.text;

    if (emailText.isEmpty) {
      context.showSnackBar('Please enter your email address.', isError: true);
      _formKey.currentState?.validate();
      return;
    }

    final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
    if (!emailRegex.hasMatch(emailText)) {
      context.showSnackBar(
        'Please enter a valid email address in proper format (e.g., name@example.com).',
        isError: true,
      );
      _formKey.currentState?.validate();
      return;
    }

    if (passwordText.isEmpty) {
      context.showSnackBar('Please enter your password.', isError: true);
      _formKey.currentState?.validate();
      return;
    }

    if (passwordText.length < 6) {
      context.showSnackBar(
        'Please enter your password (minimum 6 characters).',
        isError: true,
      );
      _formKey.currentState?.validate();
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      await ref
          .read(authNotifierProvider.notifier)
          .login(
            email: emailText.toLowerCase(),
            password: passwordText,
          );

      if (mounted) {
        context.goNamed(RouteNames.home);
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = e.toString();
        if (errorMsg.contains('No account found') ||
            errorMsg.contains('Please sign up first') ||
            errorMsg.contains('sign up first')) {
          context.showSnackBar(
            'No account found with this email. Please sign up first to create an account.',
            isError: true,
            action: SnackBarAction(
              label: 'Sign Up',
              textColor: Colors.white,
              onPressed: () {
                final emailParam = Uri.encodeComponent(emailText);
                context.go(
                  '${RoutePaths.signup}?email=$emailParam',
                  extra: emailText,
                );
              },
            ),
          );
        } else if (errorMsg.contains('Incorrect email or password') ||
            errorMsg.contains('Incorrect password') ||
            errorMsg.contains('Invalid email or password') ||
            errorMsg.contains('invalid login credentials')) {
          context.showSnackBar(
            'Incorrect email or password. Please check your credentials and try again.',
            isError: true,
          );
        } else if (errorMsg.contains('Unable to connect') ||
            errorMsg.contains('connection') ||
            errorMsg.contains('SocketException')) {
          context.showSnackBar(
            'Unable to connect to the server. Please check your connection and try again.',
            isError: true,
          );
        } else {
          context.showSnackBar(errorMsg, isError: true);
        }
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
      final providers = await ref.read(authNotifierProvider.notifier).getAvailableOAuthProviders();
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
      final providers = await ref.read(authNotifierProvider.notifier).getAvailableOAuthProviders();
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

  Future<void> _handleForgotPassword() async {
    final resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    final formKey = GlobalKey<FormState>();
    bool isSubmitting = false;
    bool isRequestPending = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (_, setDialogState) {
            return AlertDialog(
              shape: const RoundedRectangleBorder(
                borderRadius: AppSpacing.roundedLg,
              ),
              backgroundColor: Theme.of(context).cardColor,
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: AppSpacing.roundedSm,
                    ),
                    child: const Icon(
                      Icons.lock_reset_rounded,
                      color: AppColors.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Reset Password',
                    style: AppTypography.titleLarge.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Enter your registered email address and we will send you password reset instructions.',
                      style: AppTypography.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      label: 'Email',
                      hint: 'you@example.com',
                      controller: resetEmailController,
                      keyboardType: TextInputType.emailAddress,
                      prefixIcon: const Icon(
                        Icons.email_outlined,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your email';
                        }
                        if (!value.contains('@')) {
                          return 'Enter a valid email address';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Cancel',
                    style: AppTypography.labelLarge.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppSpacing.roundedMd,
                    ),
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (isRequestPending || isSubmitting) return;
                          if (!formKey.currentState!.validate()) return;
                          isRequestPending = true;
                          setDialogState(() => isSubmitting = true);
                          try {
                            await ref
                                .read(authNotifierProvider.notifier)
                                .sendPasswordResetEmail(
                                  resetEmailController.text.trim().toLowerCase(),
                                  redirectTo: kIsWeb
                                      ? Uri.base.origin
                                      : 'io.supabase.recallai://reset-callback/',
                                );
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                            if (mounted) {
                              context.showSnackBar(
                                'Password reset link sent! Please check your inbox and spam folder.',
                              );
                            }
                          } catch (e) {
                            isRequestPending = false;
                            final errText = e.toString();
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                            if (mounted) {
                              if (errText.contains('No account found') ||
                                  errText.contains('Please sign up first')) {
                                context.showSnackBar(
                                  'No account found with this email. Please sign up first.',
                                  isError: true,
                                  action: SnackBarAction(
                                    label: 'Sign Up',
                                    textColor: Colors.white,
                                    onPressed: () {
                                      final emailParam = Uri.encodeComponent(
                                        resetEmailController.text.trim(),
                                      );
                                      context.go(
                                        '${RoutePaths.signup}?email=$emailParam',
                                        extra: resetEmailController.text.trim(),
                                      );
                                    },
                                  ),
                                );
                              } else {
                                context.showSnackBar(
                                  errText,
                                  isError: true,
                                );
                              }
                            }
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Send Reset Link'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showNewPasswordDialog() async {
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isSubmitting = false;
    bool isRequestPending = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (_, setDialogState) {
            return AlertDialog(
              shape: const RoundedRectangleBorder(
                borderRadius: AppSpacing.roundedLg,
              ),
              backgroundColor: Theme.of(context).cardColor,
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: AppSpacing.roundedSm,
                    ),
                    child: const Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Create New Password',
                    style: AppTypography.titleLarge.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Enter your new password below to reset your account credentials.',
                      style: AppTypography.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      label: 'New Password',
                      hint: '••••••••',
                      controller: newPasswordController,
                      isPassword: true,
                      prefixIcon: const Icon(
                        Icons.lock_outline,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      validator: (value) {
                        final val = value ?? '';
                        final hasLetters = RegExp(r'[A-Za-z]').hasMatch(val);
                        final hasNumbers = RegExp(r'[0-9]').hasMatch(val);
                        if (val != val.trim() ||
                            val.length < 8 ||
                            !hasLetters ||
                            !hasNumbers) {
                          return 'Password must be at least 8 characters long and include both letters and numbers.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppTextField(
                      label: 'Confirm New Password',
                      hint: '••••••••',
                      controller: confirmPasswordController,
                      isPassword: true,
                      prefixIcon: const Icon(
                        Icons.lock_outline,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please confirm your new password';
                        }
                        if (value != newPasswordController.text) {
                          return 'Passwords do not match';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () {
                          ref.read(isPasswordRecoveryProvider.notifier).state = false;
                          Navigator.of(dialogContext).pop();
                        },
                  child: Text(
                    'Cancel',
                    style: AppTypography.labelLarge.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppSpacing.roundedMd,
                    ),
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (isRequestPending || isSubmitting) return;
                          if (!formKey.currentState!.validate()) return;
                          isRequestPending = true;
                          setDialogState(() => isSubmitting = true);
                          try {
                            await ref
                                .read(authNotifierProvider.notifier)
                                .updatePasswordWithoutCurrentPassword(
                                  newPasswordController.text,
                                );
                            await ref.read(authNotifierProvider.notifier).signOut();
                            ref.read(isPasswordRecoveryProvider.notifier).state = false;
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                            if (mounted) {
                              context.showSnackBar(
                                'Password updated successfully! Please sign in with your new password.',
                              );
                              context.go(RoutePaths.login);
                            }
                          } catch (e) {
                            isRequestPending = false;
                            setDialogState(() => isSubmitting = false);
                            if (mounted) {
                              context.showSnackBar(
                                e.toString(),
                                isError: true,
                              );
                            }
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Update Password'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(isPasswordRecoveryProvider, (previous, next) {
      if (next && mounted) {
        _showNewPasswordDialog();
      }
    });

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
              autovalidateMode: AutovalidateMode.onUserInteraction,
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
                    'Welcome Back',
                    style: AppTypography.headlineLarge.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Sign in to continue to RecallAI',
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Email Field
                  AppTextField(
                    label: 'Email',
                    hint: 'Enter your email',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    prefixIcon: const Icon(
                      Icons.email_outlined,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                    validator: (value) {
                      final trimmed = value?.trim().toLowerCase() ?? '';
                      final emailRegex = RegExp(
                        r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
                      );
                      if (trimmed.isEmpty || !emailRegex.hasMatch(trimmed)) {
                        return 'Please enter a valid email address in proper format (e.g., name@example.com).';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Password Field
                  AppTextField(
                    label: 'Password',
                    hint: 'Enter your password',
                    controller: _passwordController,
                    isPassword: true,
                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                    validator: (value) {
                      if (value == null || value.length < 6) {
                        return 'Please enter your password (minimum 6 characters).';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // Forgot Password Link
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _handleForgotPassword,
                      child: Text(
                        'Forgot Password?',
                        style: AppTypography.titleSmall.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Sign In Button
                  AppButton(
                    label: 'Sign In',
                    isLoading: _isLoading,
                    onPressed: _handleLogin,
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // "or continue with" Divider
                  Row(
                    children: [
                      const Expanded(child: Divider(color: AppColors.border)),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: Text(
                          'or continue with',
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider(color: AppColors.border)),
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

                  // Don't have an account? Sign Up
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        "Don't have an account? ",
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => context.goNamed(RouteNames.signup),
                        child: Text(
                          'Sign Up',
                          style: AppTypography.titleSmall.copyWith(
                            color: AppColors.primary,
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
          color: AppColors.surface,
          borderRadius: AppSpacing.roundedMd,
          border: Border.all(color: AppColors.border, width: 1.2),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: AppColors.textPrimary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: AppTypography.titleSmall.copyWith(
                  color: AppColors.textPrimary,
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
