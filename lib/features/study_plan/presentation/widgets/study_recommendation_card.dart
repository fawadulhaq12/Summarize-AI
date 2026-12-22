import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/models/study_recommendation.dart';

class StudyRecommendationCard extends StatelessWidget {
  const StudyRecommendationCard({
    super.key,
    required this.recommendation,
    required this.loading,
    required this.applied,
    required this.onApply,
  });

  final StudyRecommendation? recommendation;
  final bool loading;
  final bool applied;
  final VoidCallback onApply;

  static String _durationLabel(int days) {
    if (days == 1) return '1 day';
    if (days == 30) return '1 month';
    if (days % 7 == 0) {
      final weeks = days ~/ 7;
      return '$weeks ${weeks == 1 ? 'week' : 'weeks'}';
    }
    return '$days days';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final accent = colors.foreground(AppColors.studyWizardPrimary);
    final border = colors.outline(const Color(0xFFC4CDAE));
    final schedule = recommendation?.schedule;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        color: colors.tintedSurface(const Color(0xFFEDF3E1)),
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(11),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Icon(Icons.auto_awesome_outlined, color: accent, size: 27),
            VerticalDivider(
              width: 25,
              thickness: 1,
              indent: 4,
              endIndent: 4,
              color: border,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Recommended duration',
                    style: type.labelLarge!.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    schedule == null
                        ? (loading ? 'Finding a duration…' : 'Choose dates manually')
                        : _durationLabel(schedule.duration),
                    style: schedule == null
                        ? type.bodySmall!.copyWith(color: colors.textSecondary)
                        : type.titleLarge!.copyWith(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            if (schedule != null) ...[
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: applied || loading ? null : onApply,
                style: OutlinedButton.styleFrom(
                  foregroundColor: accent,
                  side: BorderSide(color: applied ? border : accent),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(56, 42),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  textStyle: type.labelLarge!.copyWith(fontWeight: FontWeight.w800),
                ),
                child: const Text('Apply'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
