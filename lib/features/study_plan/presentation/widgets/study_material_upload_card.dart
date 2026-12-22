import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';

class StudyMaterialUploadCard extends StatelessWidget {
  const StudyMaterialUploadCard({super.key, required this.onBrowse});

  final VoidCallback? onBrowse;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 21),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outline(const Color(0xFFC4CAB1))),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Image.asset(
              'assets/images/study_material_upload.png',
              width: 176,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Upload a document',
            textAlign: TextAlign.center,
            style: type.titleLarge!.copyWith(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, format) in [
                'PDF',
                'PPTX',
                'DOCX',
                'TXT',
              ].indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 9,
                      horizontal: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.tintedSurface(const Color(0xFFF7F8F1)),
                      border: Border.all(
                        color: colors.outline(const Color(0xFFDADDD2)),
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Column(
                      children: [
                        Image.asset(
                          'assets/images/study_material_${format.toLowerCase()}.png',
                          width: 35,
                          height: 39,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            format,
                            textAlign: TextAlign.center,
                            style: type.labelMedium!.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onBrowse,
            icon: const Icon(Icons.folder_outlined, size: 26),
            label: const Text('Browse files', textAlign: TextAlign.center),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.studyWizardPrimary,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
              textStyle: type.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Up to 50 MB',
            textAlign: TextAlign.center,
            style: type.bodyMedium!.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}
