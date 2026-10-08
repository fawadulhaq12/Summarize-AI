import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/models/summary_source.dart';

class SummarySourceHeader extends StatelessWidget {
  final SummarySource source;

  const SummarySourceHeader({super.key, required this.source});

  @override
  Widget build(BuildContext context) {
    final isPasted = source.isPastedText;

    final Color badgeColor = isPasted
        ? const Color(0xFF8B5CF6)
        : AppColors.primary;
    final Color badgeBg = isPasted
        ? const Color(0xFFF5F3FF)
        : AppColors.primaryLight;
    final IconData icon = isPasted
        ? Icons.notes_rounded
        : (source.documentType?.icon ?? Icons.description_rounded);

    final String metaString = isPasted
        ? '${source.wordCount} words • ${source.characterCount} chars • Direct Text'
        : '${source.documentType?.label ?? "Document"} • ${source.pageCount ?? 1} pages • ${source.formattedSize ?? "Ready"}';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: AppSpacing.roundedSm,
            ),
            child: Icon(icon, color: badgeColor, size: 24),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  source.title,
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  metaString,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: AppSpacing.roundedFull,
            ),
            child: Text(
              isPasted ? 'PASTED TEXT' : 'DOCUMENT',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: badgeColor,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
