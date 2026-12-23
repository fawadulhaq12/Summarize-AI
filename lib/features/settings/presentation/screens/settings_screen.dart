import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/app_brand_mark.dart';
import '../../../../core/widgets/learning_category_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../study_plan/domain/services/study_reminders.dart';
import '../../../study_plan/domain/services/study_push.dart';
import '../../../../shared/providers/core_providers.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../../shared/providers/theme_provider.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../summarizer/domain/models/summary_model.dart';
import '../providers/settings_provider.dart';
import 'study_delivery_settings.dart';
import '../../../study_plan/presentation/providers/study_plan_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final surfaceColor = isDark
        ? AppColors.darkSurface
        : AppColors.of(context).surface;
    final borderColor = isDark
        ? AppColors.darkBorder
        : AppColors.of(context).border;
    final textTertiary = isDark
        ? AppColors.darkTextTertiary
        : AppColors.of(context).textTertiary;

    ref.watch(themeModeProvider);
    ref.watch(summaryPreferenceProvider);
    final notificationsEnabled = ref.watch(notificationPreferenceProvider);

    final themeLabel = ref.read(themeModeProvider.notifier).label;
    final summaryLabel = ref.read(summaryPreferenceProvider.notifier).label;

    return AppScaffold(
      appBar: AppTransparentAppBar(
        title: 'Settings',
        fallbackRouteName: RouteNames.profile,
        onBackPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.goNamed(RouteNames.profile);
          }
        },
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Section 1: Preferences
                _buildSectionHeader('PREFERENCES', textTertiary),
                const SizedBox(height: 8),
                _buildPreferencesCard(
                  context: context,
                  ref: ref,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  themeLabel: themeLabel,
                  summaryLabel: summaryLabel,
                  notificationsEnabled: notificationsEnabled,
                ),
                const SizedBox(height: 22),

                // Section 2: About
                _buildSectionHeader('ABOUT', textTertiary),
                const SizedBox(height: 8),
                _buildAboutCard(
                  context: context,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                ),
                const SizedBox(height: 22),

                // Section 3: Sign Out Action Card
                _buildSignOutCard(
                  context: context,
                  ref: ref,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                ),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Section Header Label matching Profile screen 1:1
  Widget _buildSectionHeader(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  // ==========================================
  // Card 1 — Preferences (Core Settings)
  // ==========================================
  Widget _buildPreferencesCard({
    required BuildContext context,
    required WidgetRef ref,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required String themeLabel,
    required String summaryLabel,
    required bool notificationsEnabled,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor, width: 1.0),
        boxShadow: isDark ? null : AppSpacing.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // 1. Appearance
          _buildSettingsRow(
            context: context,
            isDark: isDark,
            icon: Icons.palette_outlined,
            title: 'Appearance',
            subtitle: themeLabel,
            onTap: () => _showAppearanceModal(context, ref, isDark),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: borderColor,
            indent: 18,
            endIndent: 18,
          ),

          // 2. Summary Preferences
          _buildSettingsRow(
            context: context,
            isDark: isDark,
            icon: LearningCategoryIcons.summary,
            title: 'Summary Preferences',
            subtitle: summaryLabel,
            onTap: () => _showSummaryPreferencesModal(context, ref, isDark),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: borderColor,
            indent: 18,
            endIndent: 18,
          ),

          // 3. Notifications (with Switch toggle & seamless card surface)
          _buildNotificationsRow(
            context: context,
            ref: ref,
            isDark: isDark,
            notificationsEnabled: notificationsEnabled,
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: borderColor,
            indent: 18,
            endIndent: 18,
          ),
          _buildSettingsRow(
            context: context,
            isDark: isDark,
            icon: Icons.schedule_rounded,
            title: 'Study notification preferences',
            subtitle: 'Quiet Hours, daily limit and revision',
            onTap: () => showDialog<void>(
              context: context,
              builder: (_) => const StudyDeliverySettings(),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // Card 2 — About
  // ==========================================
  Widget _buildAboutCard({
    required BuildContext context,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor, width: 1.0),
        boxShadow: isDark ? null : AppSpacing.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: _buildSettingsRow(
        context: context,
        isDark: isDark,
        icon: Icons.info_outline_rounded,
        title: 'About App',
        subtitle: 'v1.0.0 • Legal & App Info',
        onTap: () => _showAboutAppDialog(context, isDark),
      ),
    );
  }

  // ==========================================
  // Card 3 — Sign Out Card (Matching Profile's clean card styling)
  // ==========================================
  Widget _buildSignOutCard({
    required BuildContext context,
    required WidgetRef ref,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
  }) {
    final errorColor = isDark
        ? AppColors.darkError
        : AppColors.of(context).error;
    final hoverColor = isDark
        ? const Color(0xFF2E1919)
        : const Color(0xFFFEF2F2);
    final splashColor = errorColor.withValues(alpha: 0.15);

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor, width: 1.0),
        boxShadow: isDark ? null : AppSpacing.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showSignOutDialog(context, ref, isDark),
          hoverColor: hoverColor,
          splashColor: splashColor,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Icon(Icons.logout_rounded, color: errorColor, size: 22),
                const SizedBox(width: 14),
                Text(
                  'Sign Out',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: errorColor,
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Standard Row with Chevron
  Widget _buildSettingsRow({
    required BuildContext context,
    required bool isDark,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.of(context).textSecondary;

    return _buildSettingsRowWithTrailing(
      context: context,
      isDark: isDark,
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
      trailingWidget: Icon(
        Icons.arrow_forward_ios_rounded,
        size: 14,
        color: textSecondary,
      ),
    );
  }

  // Notifications Row with Switch
  Widget _buildNotificationsRow({
    required BuildContext context,
    required WidgetRef ref,
    required bool isDark,
    required bool notificationsEnabled,
  }) {
    final primary = isDark ? AppColors.darkPrimary : AppColors.primary;
    final subtitle = notificationsEnabled
        ? 'Study reminders & alerts'
        : 'Notifications paused';

    return _buildSettingsRowWithTrailing(
      context: context,
      isDark: isDark,
      icon: Icons.notifications_none_rounded,
      title: 'Notifications',
      subtitle: subtitle,
      onTap: () => _toggleNotifications(context, ref, !notificationsEnabled),
      trailingWidget: Switch.adaptive(
        value: notificationsEnabled,
        activeTrackColor: primary,
        activeThumbColor: isDark ? AppColors.darkBackground : Colors.white,
        inactiveTrackColor: isDark
            ? const Color(0xFF2C3527)
            : const Color(0xFFE2EED2),
        inactiveThumbColor: isDark
            ? AppColors.darkTextSecondary
            : AppColors.of(context).textSecondary,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        onChanged: (val) => _toggleNotifications(context, ref, val),
      ),
    );
  }

  // Common Base Row with Trailing Widget
  Widget _buildSettingsRowWithTrailing({
    required BuildContext context,
    required bool isDark,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Widget trailingWidget,
  }) {
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.of(context).textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.of(context).textSecondary;
    final hoverColor = isDark
        ? const Color(0xFF222A1E)
        : const Color(0xFFF9FCF5);
    final splashColor = (isDark ? AppColors.darkPrimary : AppColors.primary)
        .withValues(alpha: 0.15);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        hoverColor: hoverColor,
        splashColor: splashColor,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          child: Row(
            children: [
              Icon(icon, color: textPrimary, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                        letterSpacing: -0.1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w400,
                        color: textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              trailingWidget,
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // Preference Actions & Modals
  // ==========================================

  // Notification Toggle Handler
  Future<void> _toggleNotifications(
    BuildContext context,
    WidgetRef ref,
    bool val,
  ) async {
    if (val && studyPushSupported) {
      final owner = ref.read(authNotifierProvider).valueOrNull?.id;
      if (owner == null) return;
      try {
        await enableStudyPush(ref.read(dioClientProvider).dio, owner);
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showFeedback(
            error is StudyPushFailure
                ? error.message
                : StudyPushFailure.registrationFailed.message,
            tone: FeedbackTone.warning,
            title: 'Study reminders aren’t enabled',
            incident: 'browser-study-reminders',
            persistent: true,
            action: error == StudyPushFailure.unsupported
                ? null
                : SnackBarAction(
                    label: 'Retry',
                    onPressed: () => _toggleNotifications(context, ref, val),
                  ),
          );
        }
        return;
      }
    }
    if (val && StudyReminders.supported) {
      try {
        if (!await StudyReminders.requestPermission()) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showFeedback(
              'Allow notifications for Summarize AI in Android Settings, then choose Retry.',
              tone: FeedbackTone.warning,
              title: 'Notification permission is off',
              incident: 'android-study-reminders',
              persistent: true,
              action: SnackBarAction(
                label: 'Retry',
                onPressed: () => _toggleNotifications(context, ref, val),
              ),
            );
          }
          return;
        }
      } catch (_) {
        if (context.mounted) {
          _showToast(
            context,
            'Android could not check notification permission.',
          );
        }
        return;
      }
    }
    if (!context.mounted) return;
    if (ref.read(authNotifierProvider).valueOrNull?.id != null) {
      try {
        await ref.read(studyPlanApiProvider).setDeliveryEnabled(val);
      } catch (_) {
        if (context.mounted) {
          _showToast(
            context,
            'Could not update study reminder preferences. Try again.',
          );
        }
        return;
      }
    }
    if (!context.mounted) return;
    ref.read(notificationPreferenceProvider.notifier).setNotifications(val);
    final messenger = ScaffoldMessenger.of(context);
    messenger.resolveFeedback('browser-study-reminders');
    messenger.resolveFeedback('android-study-reminders');
    _showToast(
      context,
      val ? 'Study reminders & alerts enabled' : 'Notifications paused',
      tone: val ? FeedbackTone.success : FeedbackTone.info,
    );
  }

  // Appearance Modal
  void _showAppearanceModal(BuildContext context, WidgetRef ref, bool isDark) {
    final currentMode = ref.read(themeModeProvider);
    final surfaceElevated = isDark
        ? AppColors.darkSurfaceElevated
        : AppColors.of(context).surface;
    final borderColor = isDark
        ? AppColors.darkBorder
        : AppColors.of(context).border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.of(context).textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.of(context).textSecondary;
    final primary = isDark ? AppColors.darkPrimary : AppColors.primary;
    final primaryContainer = isDark
        ? AppColors.darkPrimaryContainer
        : AppColors.of(context).primaryLight;

    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.palette_outlined,
                      color: primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Appearance',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          'Choose your theme preference',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildChoiceTile(
                title: 'Light theme active',
                subtitle: 'Sage & cream natural theme',
                icon: Icons.light_mode_outlined,
                isSelected: currentMode == ThemeMode.light,
                isDark: isDark,
                onTap: () {
                  ref
                      .read(themeModeProvider.notifier)
                      .setThemeMode(ThemeMode.light);
                  Navigator.of(ctx).pop();
                  _showToast(context, 'Theme set to Light theme active');
                },
              ),
              _buildChoiceTile(
                title: 'Dark theme active',
                subtitle: 'Deep olive night mode',
                icon: Icons.dark_mode_outlined,
                isSelected: currentMode == ThemeMode.dark,
                isDark: isDark,
                onTap: () {
                  ref
                      .read(themeModeProvider.notifier)
                      .setThemeMode(ThemeMode.dark);
                  Navigator.of(ctx).pop();
                  _showToast(context, 'Theme set to Dark theme active');
                },
              ),
              _buildChoiceTile(
                title: 'System default active',
                subtitle: 'Matches your device setting',
                icon: Icons.settings_brightness_outlined,
                isSelected: currentMode == ThemeMode.system,
                isDark: isDark,
                onTap: () {
                  ref
                      .read(themeModeProvider.notifier)
                      .setThemeMode(ThemeMode.system);
                  Navigator.of(ctx).pop();
                  _showToast(context, 'Theme set to System default active');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Summary Preferences Modal
  void _showSummaryPreferencesModal(
    BuildContext context,
    WidgetRef ref,
    bool isDark,
  ) {
    final currentLength = ref.read(summaryPreferenceProvider);
    final surfaceElevated = isDark
        ? AppColors.darkSurfaceElevated
        : AppColors.of(context).surface;
    final borderColor = isDark
        ? AppColors.darkBorder
        : AppColors.of(context).border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.of(context).textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.of(context).textSecondary;
    final primary = isDark ? AppColors.darkPrimary : AppColors.primary;
    final primaryContainer = isDark
        ? AppColors.darkPrimaryContainer
        : AppColors.of(context).primaryLight;

    showModalBottomSheet(
      context: context,
      backgroundColor: surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.auto_awesome_outlined,
                      color: primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Summary Style',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          'Set default AI summary length & depth',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildChoiceTile(
                title: 'Concise (Short bullets)',
                subtitle: 'Key highlights & quick 2-minute recap',
                icon: Icons.short_text_rounded,
                isSelected: currentLength == SummaryLength.short,
                isDark: isDark,
                onTap: () {
                  ref
                      .read(summaryPreferenceProvider.notifier)
                      .setSummaryLength(SummaryLength.short);
                  Navigator.of(ctx).pop();
                  _showToast(context, 'Default summary set to Concise');
                },
              ),
              _buildChoiceTile(
                title: 'Balanced (Medium depth)',
                subtitle: 'Structured sections with core concepts (Default)',
                icon: Icons.notes_rounded,
                isSelected: currentLength == SummaryLength.medium,
                isDark: isDark,
                onTap: () {
                  ref
                      .read(summaryPreferenceProvider.notifier)
                      .setSummaryLength(SummaryLength.medium);
                  Navigator.of(ctx).pop();
                  _showToast(context, 'Default summary set to Balanced');
                },
              ),
              _buildChoiceTile(
                title: 'Detailed (Deep dive)',
                subtitle: 'Comprehensive analysis with formulas & flashcards',
                icon: Icons.subject_rounded,
                isSelected: currentLength == SummaryLength.long,
                isDark: isDark,
                onTap: () {
                  ref
                      .read(summaryPreferenceProvider.notifier)
                      .setSummaryLength(SummaryLength.long);
                  Navigator.of(ctx).pop();
                  _showToast(context, 'Default summary set to Detailed');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // About App Dialog with working In-App Legal Readers
  void _showAboutAppDialog(BuildContext context, bool isDark) {
    final surfaceElevated = isDark
        ? AppColors.darkSurfaceElevated
        : AppColors.of(context).surface;
    final borderColor = isDark
        ? AppColors.darkBorder
        : AppColors.of(context).border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.of(context).textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.of(context).textSecondary;
    final primary = isDark ? AppColors.darkPrimary : AppColors.primary;

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: borderColor),
        ),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        title: Row(
          children: [
            const AppBrandMark(size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Summarize AI',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  Text(
                    'Version 1.0.0+1',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Summarize AI is your intelligent study companion, empowering students and researchers to digest documents faster, test retention with AI MCQs, and master complex subjects.',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                height: 1.45,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () {
                Navigator.of(dialogCtx).pop();
                _showPrivacyPolicyReader(context, isDark);
              },
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(
                  children: [
                    Text(
                      '• Privacy Policy',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 12,
                      color: primary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            InkWell(
              onTap: () {
                Navigator.of(dialogCtx).pop();
                _showTermsOfServiceReader(context, isDark);
              },
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(
                  children: [
                    Text(
                      '• Terms of Service',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 12,
                      color: primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(
              'Close',
              style: GoogleFonts.inter(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  // In-App Privacy Policy Reader
  void _showPrivacyPolicyReader(BuildContext context, bool isDark) {
    _showLegalSheet(
      context: context,
      isDark: isDark,
      title: 'Privacy Policy',
      subtitle: 'Version 1.0.0 • Effective November 2026',
      icon: Icons.privacy_tip_outlined,
      sections: const [
        _LegalSection(
          title: '1. Information We Collect',
          content:
              'Summarize AI collects your account identifier (name, email) and document contents you choose to upload for automated analysis and revision planning.',
        ),
        _LegalSection(
          title: '2. How We Use Information',
          content:
              'We use your uploaded documents exclusively to produce structured summaries, flashcards, and revision calendars for your personal study goals.',
        ),
        _LegalSection(
          title: '3. Data Protection & Security',
          content:
              'All documents and study materials are protected using industry-standard encryption in transit and at rest.',
        ),
        _LegalSection(
          title: '4. No Model Training on User Data',
          content:
              'Your uploaded files and notes are never sold, rented, or used to train third-party public machine learning models.',
        ),
        _LegalSection(
          title: '5. Account & Data Deletion',
          content:
              'You retain full ownership of your data and can delete your documents or sign out of your session at any time.',
        ),
      ],
    );
  }

  // In-App Terms of Service Reader
  void _showTermsOfServiceReader(BuildContext context, bool isDark) {
    _showLegalSheet(
      context: context,
      isDark: isDark,
      title: 'Terms of Service',
      subtitle: 'Version 1.0.0 • Effective November 2026',
      icon: Icons.description_outlined,
      sections: const [
        _LegalSection(
          title: '1. Acceptance of Terms',
          content:
              'By accessing Summarize AI, you agree to be bound by these Terms of Service and applicable educational software guidelines.',
        ),
        _LegalSection(
          title: '2. Permitted Educational Use',
          content:
              'Summarize AI is designed to support student learning, study productivity, and knowledge retention. It is intended for personal revision and academic preparation.',
        ),
        _LegalSection(
          title: '3. Content Ownership',
          content:
              'You retain all intellectual property rights in original lecture materials, notes, and documents you process within the app.',
        ),
        _LegalSection(
          title: '4. AI Output Disclaimer',
          content:
              'Generated summaries and practice items assist your study flow. Always cross-reference crucial definitions with primary textbooks and course instructors.',
        ),
        _LegalSection(
          title: '5. User Responsibilities',
          content:
              'You are responsible for maintaining your login security and ensuring uploaded files respect copyright and academic integrity standards.',
        ),
      ],
    );
  }

  // Common Legal Modal Sheet
  void _showLegalSheet({
    required BuildContext context,
    required bool isDark,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<_LegalSection> sections,
  }) {
    final surfaceElevated = isDark
        ? AppColors.darkSurfaceElevated
        : AppColors.of(context).surface;
    final borderColor = isDark
        ? AppColors.darkBorder
        : AppColors.of(context).border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.of(context).textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.of(context).textSecondary;
    final primary = isDark ? AppColors.darkPrimary : AppColors.primary;
    final primaryContainer = isDark
        ? AppColors.darkPrimaryContainer
        : AppColors.of(context).primaryLight;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          expand: false,
          builder: (ctx, scrollController) => Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: borderColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: primary, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: textSecondary),
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: borderColor),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    physics: const BouncingScrollPhysics(),
                    itemCount: sections.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 16),
                    itemBuilder: (_, index) {
                      final s = sections[index];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.title,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s.content,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              height: 1.5,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Sign Out Confirmation Dialog
  Future<void> _showSignOutDialog(
    BuildContext context,
    WidgetRef ref,
    bool isDark,
  ) async {
    final surfaceElevated = isDark
        ? AppColors.darkSurfaceElevated
        : AppColors.of(context).surface;
    final borderColor = isDark
        ? AppColors.darkBorder
        : AppColors.of(context).border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.of(context).textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.of(context).textSecondary;
    final errorColor = isDark
        ? AppColors.darkError
        : AppColors.of(context).error;
    final errorBg = isDark ? const Color(0xFF3B1818) : const Color(0xFFFEE2E2);

    await showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: borderColor),
        ),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: errorBg, shape: BoxShape.circle),
              child: Icon(Icons.logout_rounded, color: errorColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Sign Out',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Sign in again to access your study plans and documents. Your saved work will remain in your account.',
          style: GoogleFonts.inter(
            fontSize: 14,
            height: 1.45,
            color: textSecondary,
          ),
        ),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: borderColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: textPrimary,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: errorColor,
              foregroundColor: Theme.of(context).colorScheme.onError,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            ),
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              try {
                await ref.read(authNotifierProvider.notifier).signOut();
                if (context.mounted) context.goNamed(RouteNames.login);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showFeedback(
                    'Couldn’t sign out. Please try again.',
                    tone: FeedbackTone.error,
                  );
                }
              }
            },
            child: Text(
              'Sign Out',
              style: GoogleFonts.inter(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  // Common Choice Tile for Sheets
  Widget _buildChoiceTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final primary = isDark ? AppColors.darkPrimary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;

    return Material(
      color: Colors.transparent,
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: isSelected ? primary : textSecondary),
        title: Text(
          title,
          style: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: textPrimary,
          ),
        ),
        subtitle: subtitle.isNotEmpty
            ? Text(
                subtitle,
                style: GoogleFonts.inter(fontSize: 12.5, color: textSecondary),
              )
            : null,
        trailing: isSelected
            ? Icon(Icons.check_circle_rounded, color: primary)
            : Icon(Icons.circle_outlined, color: borderColor),
        contentPadding: EdgeInsets.zero,
      ),
    );
  }

  void _showToast(
    BuildContext context,
    String message, {
    FeedbackTone tone = FeedbackTone.info,
  }) {
    ScaffoldMessenger.of(context).showFeedback(message, tone: tone);
  }
}

class _LegalSection {
  final String title;
  final String content;

  const _LegalSection({required this.title, required this.content});
}
