import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/dashboard_entities.dart';

class RecentDocuments extends StatelessWidget {
  final List<RecentDocumentItem> documents;

  const RecentDocuments({super.key, required this.documents});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Recent Documents',
                style: AppTypography.of(context).titleMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.of(context).textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () => context.goNamed(RouteNames.documents),
              child: Text(
                'See All',
                style: AppTypography.of(context).titleSmall!.copyWith(
                  color: AppColors.of(context).primaryAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: documents.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            final doc = documents[index];
            final isPdf = doc.fileType.toLowerCase() == 'pdf';

            return Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.of(context).surface,
                borderRadius: AppSpacing.roundedMd,
                border: Border.all(color: AppColors.of(context).border),
                boxShadow: AppSpacing.subtleShadow,
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isPdf
                          ? AppColors.of(
                              context,
                            ).tintedSurface(const Color(0xFFFEE2E2))
                          : AppColors.of(
                              context,
                            ).tintedSurface(const Color(0xFFE0F2FE)),
                      borderRadius: AppSpacing.roundedSm,
                    ),
                    child: Icon(
                      isPdf
                          ? Icons.picture_as_pdf_rounded
                          : Icons.description_rounded,
                      color: isPdf
                          ? AppColors.of(
                              context,
                            ).foreground(const Color(0xFFEF4444))
                          : AppColors.of(
                              context,
                            ).foreground(const Color(0xFF0284C7)),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          doc.title,
                          style: AppTypography.of(context).titleSmall!.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.of(context).textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${doc.pageCount} pages • ${Formatters.timeAgo(doc.updatedAt)}',
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            color: AppColors.of(context).textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: AppColors.of(context).textTertiary,
                      size: 20,
                    ),
                    onPressed: () {
                      context.goNamed(RouteNames.documents);
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
