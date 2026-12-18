import 'package:flutter/material.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/models/summary_source.dart';
import '../../../../app/theme/app_colors.dart';

class SummarySourceHeader extends StatelessWidget {
  final SummarySource source;

  const SummarySourceHeader({super.key, required this.source});

  @override
  Widget build(BuildContext context) {
    final isPasted = source.isPastedText;

    final Color badgeColor = isPasted
        ? const Color(0xFF8B5CF6)
        : const Color(0xFF344C18);
    final Color badgeBg = isPasted
        ? const Color(0xFFF5F3FF)
        : const Color(0xFFEBF1E3);
    final IconData icon = isPasted
        ? Icons.notes_rounded
        : (source.documentType?.icon ?? Icons.description_rounded);

    final String metaString;
    if (isPasted) {
      metaString =
          '${source.wordCount} words • ${source.characterCount} chars • Direct Text';
    } else {
      final List<String> parts = [];
      final fileNameLower = (source.fileName ?? source.title).toLowerCase();

      // Format/type
      if (fileNameLower.endsWith('.pptx') || fileNameLower.endsWith('.ppt')) {
        parts.add('PPTX');
      } else if (fileNameLower.endsWith('.pdf')) {
        parts.add('PDF');
      } else if (fileNameLower.endsWith('.docx') ||
          fileNameLower.endsWith('.doc')) {
        parts.add('DOCX');
      } else if (fileNameLower.endsWith('.txt')) {
        parts.add('TXT');
      } else if (source.documentType != null) {
        parts.add(source.documentType!.label);
      } else {
        parts.add('Document');
      }

      // Page / Slide count
      if (source.pageCount != null && source.pageCount! > 0) {
        final isSlide =
            fileNameLower.endsWith('.pptx') || fileNameLower.endsWith('.ppt');
        if (isSlide) {
          parts.add(
            source.pageCount == 1 ? '1 Slide' : '${source.pageCount} Slides',
          );
        } else {
          parts.add(
            source.pageCount == 1 ? '1 Page' : '${source.pageCount} Pages',
          );
        }
      }

      // Size
      if (source.formattedSize != null && source.formattedSize!.isNotEmpty) {
        parts.add(source.formattedSize!);
      }

      metaString = parts.isNotEmpty ? parts.join(' • ') : 'Ready';
    }

    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: AppColors.of(context).tintedSurface(const Color(0xFFFFFFFF)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCE3D3), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF17213C).withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: badgeColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  source.title,
                  style: AppTypography.of(context).titleSmall!.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: AppColors.of(
                      context,
                    ).foreground(const Color(0xFF182012)),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  metaString,
                  style: AppTypography.of(context).bodySmall!.copyWith(
                    color: AppColors.of(
                      context,
                    ).foreground(const Color(0xFF4A5542)),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(20),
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
