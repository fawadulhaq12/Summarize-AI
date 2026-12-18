import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/services/document_picker_service.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../../core/widgets/field_validation.dart';
import '../../../authentication/domain/entities/user_entity.dart';
import '../../../authentication/presentation/auth_form_validators.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isAvatarHovered = false;

  static const String _defaultAvatarUrl =
      'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150';

  static const List<String> _presetAvatars = [
    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150',
    'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150',
    'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=150',
    'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=150',
  ];

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authNotifierProvider).value;

    return AppScaffold(
      appBar: AppTransparentAppBar(
        title: 'Profile',
        fallbackRouteName: RouteNames.home,
        onBackPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.goNamed(RouteNames.home);
          }
        },
        actions: [
          IconButton(
            icon: Icon(
              Icons.settings_outlined,
              color: AppColors.of(context).textPrimary,
              size: 22,
            ),
            tooltip: 'Settings',
            onPressed: () => context.pushNamed(RouteNames.settings),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Profile Header Card
                _buildProfileHeaderCard(context, user),
                const SizedBox(height: 22),

                // 2. Personal Information Section
                _buildSectionHeader('PERSONAL INFORMATION'),
                const SizedBox(height: 8),
                _buildPersonalInfoCard(context, user),
                const SizedBox(height: 22),

                // 3. Account Security Section
                _buildSectionHeader('ACCOUNT SECURITY'),
                const SizedBox(height: 8),
                _buildSecurityCard(context),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Section Header Label
  Widget _buildSectionHeader(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppColors.of(context).textTertiary,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  // ==========================================
  // 1. Profile Header Card
  // ==========================================
  Widget _buildProfileHeaderCard(BuildContext context, UserEntity? user) {
    final avatarUrl = user?.avatarUrl ?? _defaultAvatarUrl;
    final fullName = user?.fullName ?? 'Alex Johnson';
    final email = user?.email ?? 'alex.johnson@example.com';
    final profileType = (user?.profileType?.name ?? 'student').toUpperCase();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.of(context).border, width: 1.0),
        boxShadow: AppSpacing.cardShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      child: Column(
        children: [
          // Large Avatar with Camera Badge & Hover
          MouseRegion(
            onEnter: (_) => setState(() => _isAvatarHovered = true),
            onExit: (_) => setState(() => _isAvatarHovered = false),
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => _showChangePictureModal(context),
              child: Tooltip(
                message: 'Change profile photo',
                child: SizedBox(
                  width: 90,
                  height: 90,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 86,
                        height: 86,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.of(context).primaryLight,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _buildAvatarImage(avatarUrl, size: 86),
                      ),
                      // Hover Overlay
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 180),
                        opacity: _isAvatarHovered ? 1.0 : 0.0,
                        child: Container(
                          width: 86,
                          height: 86,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black.withValues(alpha: 0.45),
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                      // Circular Camera Badge
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.of(context).surface,
                              width: 2.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.camera_alt_rounded,
                              color: Colors.white,
                              size: 13,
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
          const SizedBox(height: 14),

          // User Name
          Text(
            fullName,
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.of(context).textPrimary,
              letterSpacing: -0.3,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),

          // User Email
          Text(
            email,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: AppColors.of(context).textSecondary,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),

          // Profile Type Tag
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.of(context).primaryLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'ACTIVE: $profileType',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.of(context).primaryAccent,
                letterSpacing: 0.4,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Edit Profile Button
          OutlinedButton.icon(
            icon: Icon(
              Icons.edit_outlined,
              size: 16,
              color: AppColors.of(context).primaryAccent,
            ),
            label: Text(
              'Edit Profile',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.of(context).primaryAccent,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: AppColors.of(context).border, width: 1.2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
            ),
            onPressed: () => _showEditProfileModal(context, user),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 2. Personal Information Card
  // ==========================================
  Widget _buildPersonalInfoCard(BuildContext context, UserEntity? user) {
    final fullName = user?.fullName ?? 'Alex Johnson';
    final email = user?.email ?? 'alex.johnson@example.com';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.of(context).border, width: 1.0),
        boxShadow: AppSpacing.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Row 1: Full Name
          _buildInfoRow(
            icon: Icons.person_outline_rounded,
            label: 'Full Name',
            value: fullName,
            onTap: () => _showEditProfileModal(context, user),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: AppColors.of(context).border,
            indent: 18,
            endIndent: 18,
          ),

          // Row 2: Email Address
          _buildInfoRow(
            icon: Icons.mail_outline_rounded,
            label: 'Email Address',
            value: email,
            onTap: () => _showEditProfileModal(context, user),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: AppColors.of(context).border,
            indent: 18,
            endIndent: 18,
          ),

          // Row 3: Account Status
          _buildInfoRow(
            icon: Icons.verified_user_outlined,
            label: 'Account Status',
            value: 'Active Member • Since Nov 2025',
            showChevron: false,
          ),
        ],
      ),
    );
  }

  // Single Info Row (Label above, larger clear value below)
  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    bool isValueEmpty = false,
    bool showChevron = true,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        hoverColor: const Color(0xFFF9FCF5),
        splashColor: AppColors.of(context).primaryLight.withValues(alpha: 0.35),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Icon(icon, color: AppColors.of(context).textPrimary, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.of(context).textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: isValueEmpty
                            ? AppColors.of(context).primaryAccent
                            : AppColors.of(context).textPrimary,
                        letterSpacing: -0.1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (showChevron)
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: AppColors.of(context).textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // 3. Account Security Card
  // ==========================================
  Widget _buildSecurityCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.of(context).border, width: 1.0),
        boxShadow: AppSpacing.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showChangePasswordModal(context),
          hoverColor: const Color(0xFFF9FCF5),
          splashColor: AppColors.of(
            context,
          ).primaryLight.withValues(alpha: 0.35),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.of(context).textPrimary,
                  size: 22,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Change Password',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.of(context).textPrimary,
                          letterSpacing: -0.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Update your login password',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                          color: AppColors.of(context).textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: AppColors.of(context).textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Avatar Image Builder
  Widget _buildAvatarImage(String avatarUrl, {double size = 56}) {
    if (avatarUrl.startsWith('data:image')) {
      try {
        final commaIndex = avatarUrl.indexOf(',');
        final base64Str = commaIndex != -1
            ? avatarUrl.substring(commaIndex + 1)
            : avatarUrl;
        final bytes = base64Decode(base64Str);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: size,
          height: size,
          errorBuilder: (_, __, ___) => Icon(
            Icons.person,
            color: AppColors.of(context).primaryAccent,
            size: size * 0.5,
          ),
        );
      } catch (_) {}
    }

    return CachedNetworkImage(
      imageUrl: avatarUrl,
      fit: BoxFit.cover,
      width: size,
      height: size,
      placeholder: (context, url) => Container(
        color: AppColors.of(context).primaryLight,
        child: Icon(
          Icons.person,
          color: AppColors.of(context).primaryAccent,
          size: size * 0.5,
        ),
      ),
      errorWidget: (context, url, error) => Container(
        color: AppColors.of(context).primaryLight,
        child: Icon(
          Icons.person,
          color: AppColors.of(context).primaryAccent,
          size: size * 0.5,
        ),
      ),
    );
  }

  // ==========================================
  // Modals & Bottom Sheets
  // ==========================================

  // Edit Profile Modal (Name & Email)
  Future<void> _showEditProfileModal(
    BuildContext context,
    UserEntity? user,
  ) async {
    final nameController = TextEditingController(
      text: user?.fullName ?? 'Alex Johnson',
    );
    final emailController = TextEditingController(
      text: user?.email ?? 'alex.johnson@example.com',
    );
    final formKey = GlobalKey<FormState>();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.of(context).border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.of(context).primaryLight,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.edit_rounded,
                          color: AppColors.of(context).primaryAccent,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Edit Profile',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.of(context).textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Update your personal information below:',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppColors.of(context).textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Name Field
                  TextFormField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: const Icon(
                        Icons.person_outline_rounded,
                        size: 20,
                      ),
                      filled: true,
                      fillColor: AppColors.of(context).background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppColors.of(context).border,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppColors.of(context).border,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppColors.of(context).primaryAccent,
                          width: 1.5,
                        ),
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Please enter your full name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Email Field
                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email Address',
                      prefixIcon: const Icon(
                        Icons.mail_outline_rounded,
                        size: 20,
                      ),
                      filled: true,
                      fillColor: AppColors.of(context).background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppColors.of(context).border,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppColors.of(context).border,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppColors.of(context).primaryAccent,
                          width: 1.5,
                        ),
                      ),
                    ),
                    validator: (val) {
                      if (val == null ||
                          val.trim().isEmpty ||
                          !val.contains('@') ||
                          !val.contains('.')) {
                        return 'Please enter a valid email address';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 22),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: AppColors.of(context).border,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          child: Text(
                            'Cancel',
                            style: GoogleFonts.inter(
                              color: AppColors.of(context).textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: () async {
                            if (formKey.currentState?.validate() ?? false) {
                              final messenger = ScaffoldMessenger.of(context);
                              final nav = Navigator.of(sheetCtx);
                              final newName = nameController.text.trim();
                              final newEmail = emailController.text.trim();

                              await ref
                                  .read(authNotifierProvider.notifier)
                                  .updateProfile(
                                    fullName: newName,
                                    email: newEmail,
                                  );

                              if (mounted) {
                                if (nav.canPop()) {
                                  nav.pop();
                                }
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: const Row(
                                      children: [
                                        Icon(
                                          Icons.check_circle_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                        SizedBox(width: 10),
                                        Text('Profile updated successfully'),
                                      ],
                                    ),
                                    backgroundColor: AppColors.primary,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          child: Text(
                            'Save Changes',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w700,
                            ),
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

  // Change Profile Picture Modal
  Future<void> _showChangePictureModal(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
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
                    color: AppColors.of(context).border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Change Profile Photo',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.of(context).textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Upload a picture from your device or select a preset:',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.of(context).textSecondary,
                ),
              ),
              const SizedBox(height: 18),

              // 1. Upload from device
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.of(context).primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.upload_file_rounded,
                    color: AppColors.of(context).primaryAccent,
                    size: 22,
                  ),
                ),
                title: Text(
                  'Upload from device',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: AppColors.of(context).textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Supports PNG, JPG, or WEBP',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.of(context).textSecondary,
                  ),
                ),
                trailing: Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: AppColors.of(context).textSecondary,
                ),
                contentPadding: EdgeInsets.zero,
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  await _pickAndUploadImage();
                },
              ),
              const SizedBox(height: 14),

              // 2. Preset Avatars
              Text(
                'Or choose a preset avatar:',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.of(context).textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: _presetAvatars.map((url) {
                  return GestureDetector(
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      Navigator.of(sheetCtx).pop();
                      await ref
                          .read(authNotifierProvider.notifier)
                          .updateProfile(avatarUrl: url);
                      if (mounted) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: const Text('Profile photo updated!'),
                            backgroundColor: AppColors.primary,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        );
                      }
                    },
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.primary, width: 2),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: CachedNetworkImage(
                        imageUrl: url,
                        fit: BoxFit.cover,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // 3. Remove Photo
              Center(
                child: TextButton.icon(
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.of(context).error,
                    size: 18,
                  ),
                  label: Text(
                    'Remove photo',
                    style: GoogleFonts.inter(
                      color: AppColors.of(context).error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final palette = AppColors.of(context);
                    Navigator.of(sheetCtx).pop();
                    await ref
                        .read(authNotifierProvider.notifier)
                        .updateProfile(avatarUrl: '');
                    if (mounted) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: const Text('Profile photo removed'),
                          backgroundColor: palette.textPrimary,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // File Picker & Image Upload handler
  Future<void> _pickAndUploadImage() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await DocumentPickerService.pickDocument(
        allowedExtensions: ['png', 'jpg', 'jpeg', 'webp'],
        withData: true,
      );

      if (result.isSuccess && result.file != null) {
        final bytes = result.file!.bytes;
        if (bytes != null && bytes.isNotEmpty) {
          await ref
              .read(authNotifierProvider.notifier)
              .uploadAvatar(bytes: bytes, filename: result.file!.name);
        } else if (result.file!.path != null) {
          await ref
              .read(authNotifierProvider.notifier)
              .updateProfile(avatarUrl: result.file!.path!);
        }

        if (mounted) {
          messenger.showSnackBar(
            SnackBar(
              content: const Text('Profile photo updated successfully!'),
              backgroundColor: AppColors.primary,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Unable to load image. Please try again.'),
            backgroundColor: AppColors.of(context).error,
          ),
        );
      }
    }
  }

  // Change Password Modal
  void _showChangePasswordModal(BuildContext context) {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    var obscureCurrent = true;
    var obscureNew = true;
    var obscureConfirm = true;
    final pwdFormKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Form(
                  key: pwdFormKey,
                  autovalidateMode: AutovalidateMode.onUnfocus,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.of(context).border,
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
                              color: AppColors.of(context).primaryLight,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.lock_outline_rounded,
                              color: AppColors.of(context).primaryAccent,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Change Password',
                                style: GoogleFonts.inter(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.of(context).textPrimary,
                                ),
                              ),
                              Text(
                                'Update your login password securely',
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  color: AppColors.of(context).textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Current Password
                      FieldValidation(
                        validator: (value) => value == null || value.isEmpty
                            ? 'Current password is required.'
                            : null,
                        builder: (key, validator, onChanged) => TextFormField(
                          key: key,
                          controller: currentPasswordController,
                          validator: validator,
                          onChanged: onChanged,
                          obscureText: obscureCurrent,
                          decoration: InputDecoration(
                            labelText: 'Current Password',
                            filled: true,
                            fillColor: AppColors.of(context).background,
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              size: 20,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscureCurrent
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                              ),
                              onPressed: () {
                                setModalState(() {
                                  obscureCurrent = !obscureCurrent;
                                });
                              },
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppColors.of(context).border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppColors.of(context).border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppColors.of(context).primaryAccent,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // New Password
                      FieldValidation(
                        validator: AuthFormValidators.signInPassword,
                        builder: (key, validator, onChanged) => TextFormField(
                          key: key,
                          controller: newPasswordController,
                          validator: validator,
                          onChanged: onChanged,
                          obscureText: obscureNew,
                          decoration: InputDecoration(
                            labelText: 'New Password',
                            filled: true,
                            fillColor: AppColors.of(context).background,
                            prefixIcon: const Icon(
                              Icons.lock_reset_rounded,
                              size: 20,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscureNew
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                              ),
                              onPressed: () {
                                setModalState(() {
                                  obscureNew = !obscureNew;
                                });
                              },
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppColors.of(context).border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppColors.of(context).border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppColors.of(context).primaryAccent,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Confirm Password
                      FieldValidation(
                        validator: (value) =>
                            AuthFormValidators.confirmPassword(
                              value,
                              newPasswordController.text,
                            ),
                        revalidateWhen: newPasswordController,
                        builder: (key, validator, onChanged) => TextFormField(
                          key: key,
                          controller: confirmPasswordController,
                          validator: validator,
                          onChanged: onChanged,
                          obscureText: obscureConfirm,
                          decoration: InputDecoration(
                            labelText: 'Confirm New Password',
                            filled: true,
                            fillColor: AppColors.of(context).background,
                            prefixIcon: const Icon(
                              Icons.check_circle_outline,
                              size: 20,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscureConfirm
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                              ),
                              onPressed: () {
                                setModalState(() {
                                  obscureConfirm = !obscureConfirm;
                                });
                              },
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppColors.of(context).border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppColors.of(context).border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppColors.of(context).primaryAccent,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: () async {
                            if (pwdFormKey.currentState?.validate() ?? false) {
                              final messenger = ScaffoldMessenger.of(context);
                              final palette = AppColors.of(context);
                              final nav = Navigator.of(sheetCtx);
                              try {
                                await ref
                                    .read(authNotifierProvider.notifier)
                                    .changePassword(
                                      currentPassword:
                                          currentPasswordController.text,
                                      newPassword: newPasswordController.text,
                                    );
                                if (mounted) {
                                  nav.pop();
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: const Row(
                                        children: [
                                          Icon(
                                            Icons.check_circle_rounded,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                          SizedBox(width: 10),
                                          Text(
                                            'Password updated successfully!',
                                          ),
                                        ],
                                      ),
                                      backgroundColor: AppColors.primary,
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (mounted) {
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(e.toString()),
                                      backgroundColor: palette.error,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              }
                            }
                          },
                          child: Text(
                            'Update Password',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w700,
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
        },
      ),
    );
  }
}
