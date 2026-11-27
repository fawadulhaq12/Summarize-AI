import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../shared/providers/core_providers.dart';
import '../providers/auth_provider.dart';

/// Screen displayed when user clicks password reset link from email.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleResetPassword() async {
    // 1. Verify link has not expired
    if (kIsWeb) {
      final uri = Uri.base;
      if (uri.toString().contains('otp_expired') ||
          uri.toString().contains('error_code=otp_expired') ||
          uri.fragment.contains('error_description=Email+link+is+invalid')) {
        context.showSnackBar(
          'This password reset link has expired. Please request a new one.',
          isError: true,
        );
        ref.read(isPasswordRecoveryProvider.notifier).state = false;
        context.go(RoutePaths.login);
        return;
      }
    }

    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    // 2. Pre-flight input validations with immediate visual feedback
    if (newPassword.isEmpty) {
      context.showSnackBar('Please enter your new password.', isError: true);
      _formKey.currentState?.validate();
      return;
    }

    if (newPassword != newPassword.trim()) {
      context.showSnackBar('Password cannot begin or end with spaces.', isError: true);
      _formKey.currentState?.validate();
      return;
    }

    if (newPassword.length < 8) {
      context.showSnackBar(
        'Password must be at least 8 characters long and include both letters and numbers.',
        isError: true,
      );
      _formKey.currentState?.validate();
      return;
    }

    final hasLetters = RegExp(r'[A-Za-z]').hasMatch(newPassword);
    final hasNumbers = RegExp(r'[0-9]').hasMatch(newPassword);
    if (!hasLetters || !hasNumbers) {
      context.showSnackBar(
        'Password must be at least 8 characters long and include both letters and numbers.',
        isError: true,
      );
      _formKey.currentState?.validate();
      return;
    }

    if (confirmPassword.isEmpty) {
      context.showSnackBar('Please confirm your new password.', isError: true);
      _formKey.currentState?.validate();
      return;
    }

    if (newPassword != confirmPassword) {
      context.showSnackBar(
        'Passwords do not match. Please re-enter the same password.',
        isError: true,
      );
      _formKey.currentState?.validate();
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      // 3. Update password in Supabase Auth & DB
      await ref
          .read(authNotifierProvider.notifier)
          .updatePasswordWithoutCurrentPassword(newPassword);

      // 4. Immediately invalidate recovery session and clear local tokens
      ref.read(isPasswordRecoveryProvider.notifier).state = false;
      try {
        await ref.read(authNotifierProvider.notifier).signOut();
      } catch (_) {}
      try {
        await ref.read(secureStorageServiceProvider).clearTokens();
      } catch (_) {}

      // 5. Confirmation and routing to Login
      if (mounted) {
        setState(() => _isLoading = false);
        context.showSnackBar(
          'Password updated successfully! Please sign in with your new password.',
        );
        context.go(RoutePaths.login);
      }
    } catch (e) {
      final errorMsg = e.toString();
      if (mounted) {
        if (errorMsg.contains('expired') ||
            errorMsg.contains('otp_expired') ||
            errorMsg.contains('invalid') ||
            errorMsg.contains('not authorized')) {
          context.showSnackBar(
            'This password reset link has expired. Please request a new one.',
            isError: true,
          );
          ref.read(isPasswordRecoveryProvider.notifier).state = false;
          context.go(RoutePaths.login);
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

  Future<void> _handleCancel() async {
    ref.read(isPasswordRecoveryProvider.notifier).state = false;
    try {
      await ref.read(authNotifierProvider.notifier).signOut();
    } catch (_) {}
    try {
      await ref.read(secureStorageServiceProvider).clearTokens();
    } catch (_) {}
    if (mounted) {
      context.go(RoutePaths.login);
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
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App Branding Logo Badge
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
                        Icons.lock_reset_rounded,
                        color: Colors.white,
                        size: 38,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Heading & Subtitle
                  Text(
                    'Create New Password',
                    style: AppTypography.headlineLarge.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Enter a strong new password for your Summarize AI account',
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Field 1: Enter New Password
                  AppTextField(
                    label: 'Enter New Password',
                    hint: 'Enter new password',
                    controller: _newPasswordController,
                    isPassword: true,
                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                    validator: (value) {
                      final val = value ?? '';
                      final hasLetters = RegExp(r'[A-Za-z]').hasMatch(val);
                      final hasNumbers = RegExp(r'[0-9]').hasMatch(val);
                      if (val.isEmpty) {
                        return 'Please enter your new password.';
                      }
                      if (val != val.trim()) {
                        return 'Password cannot begin or end with spaces.';
                      }
                      if (val.length < 8 || !hasLetters || !hasNumbers) {
                        return 'Password must be at least 8 characters long and include both letters and numbers.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Field 2: Confirm New Password
                  AppTextField(
                    label: 'Confirm New Password',
                    hint: 'Re-enter new password',
                    controller: _confirmPasswordController,
                    isPassword: true,
                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please confirm your new password.';
                      }
                      if (value != _newPasswordController.text) {
                        return 'Passwords do not match. Please re-enter the same password.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Primary Button ("Save New Password")
                  AppButton(
                    label: 'Save New Password',
                    isLoading: _isLoading,
                    onPressed: _isLoading ? null : _handleResetPassword,
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Secondary Link ("Back to Sign In")
                  Center(
                    child: TextButton.icon(
                      onPressed: _isLoading ? null : _handleCancel,
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      label: Text(
                        'Back to Sign In',
                        style: AppTypography.labelLarge.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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
