import '../../../../core/widgets/learning_category_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../dashboard/presentation/widgets/recent_summaries_section.dart';
import '../providers/summary_provider.dart';

/// Full history screen displaying all past and saved AI summaries.
class SummaryHistoryScreen extends ConsumerStatefulWidget {
  const SummaryHistoryScreen({super.key});

  @override
  ConsumerState<SummaryHistoryScreen> createState() =>
      _SummaryHistoryScreenState();
}

class _SummaryHistoryScreenState extends ConsumerState<SummaryHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _filterSavedOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recentAsync = ref.watch(recentSummariesProvider);

    return AppScaffold(
      backgroundColor: AppColors.of(
        context,
      ).tintedSurface(const Color(0xFFF3F5EE)),
      appBar: const AppTransparentAppBar(
        title: 'Summary History',
        fallbackRouteName: RouteNames.home,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: recentAsync.when(
            loading: () => Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.of(
                    context,
                  ).foreground(const Color(0xFF344C18)),
                ),
              ),
            ),
            error: (err, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 40,
                      color: AppColors.of(context).error,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Failed to load summary history',
                      style: AppTypography.of(context).titleMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.of(context).textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$err',
                      textAlign: TextAlign.center,
                      style: AppTypography.of(context).bodySmall!.copyWith(
                        color: AppColors.of(context).textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(recentSummariesProvider),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF344C18),
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
            data: (summaries) {
              final query = _searchController.text.trim().toLowerCase();
              final filtered = summaries.where((s) {
                if (_filterSavedOnly && !s.isSaved) return false;
                if (query.isEmpty) return true;
                return s.documentTitle.toLowerCase().contains(query) ||
                    s.content.toLowerCase().contains(query);
              }).toList();

              return RefreshIndicator(
                color: AppColors.of(
                  context,
                ).foreground(const Color(0xFF344C18)),
                onRefresh: () async {
                  ref.invalidate(recentSummariesProvider);
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 12.0,
                  ),
                  children: [
                    // Subtitle & Metrics Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'All Synthesized Summaries',
                                style: AppTypography.of(context).titleMedium!
                                    .copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.of(context).textPrimary,
                                      fontSize: 16,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${summaries.length} total ${summaries.length == 1 ? "summary" : "summaries"} generated',
                                style: AppTypography.of(context).bodySmall!
                                    .copyWith(
                                      color: AppColors.of(
                                        context,
                                      ).foreground(const Color(0xFF4A5542)),
                                      fontSize: 12.5,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Saved Filter Chip
                        FilterChip(
                          label: Text(
                            'Saved Only',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: _filterSavedOnly
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _filterSavedOnly
                                  ? AppColors.of(
                                      context,
                                    ).foreground(const Color(0xFF344C18))
                                  : AppColors.of(
                                      context,
                                    ).foreground(const Color(0xFF4A5542)),
                            ),
                          ),
                          selected: _filterSavedOnly,
                          onSelected: (val) {
                            setState(() => _filterSavedOnly = val);
                          },
                          backgroundColor: AppColors.of(context).surface,
                          selectedColor: AppColors.of(
                            context,
                          ).tintedSurface(const Color(0xFFEBF1E3)),
                          checkmarkColor: AppColors.of(
                            context,
                          ).foreground(const Color(0xFF344C18)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: _filterSavedOnly
                                  ? const Color(0xFF344C18)
                                  : AppColors.of(
                                      context,
                                    ).outline(const Color(0xFFDCE3D3)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Search Field
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.of(context).surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.of(
                            context,
                          ).outline(const Color(0xFFDCE3D3)),
                        ),
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 13.5),
                        decoration: InputDecoration(
                          hintText: 'Search summaries by title or content...',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: AppColors.of(context).textTertiary,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 19,
                            color: AppColors.of(
                              context,
                            ).foreground(const Color(0xFF4A5542)),
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.clear_rounded,
                                    size: 17,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Empty State
                    if (filtered.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        decoration: BoxDecoration(
                          color: AppColors.of(context).surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.of(
                              context,
                            ).outline(const Color(0xFFDCE3D3)),
                          ),
                        ),
                        child: Center(
                          child: Column(
                            children: [
                              const LearningCategoryIcon(
                                LearningCategory.summary,
                                size: 44,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                query.isNotEmpty
                                    ? 'No matching summaries found'
                                    : 'No summaries in history yet',
                                style: AppTypography.of(context).titleSmall!
                                    .copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.of(context).textPrimary,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                query.isNotEmpty
                                    ? 'Try adjusting your search terms.'
                                    : 'Summaries you generate from text or documents will appear here.',
                                textAlign: TextAlign.center,
                                style: AppTypography.of(context).bodySmall!
                                    .copyWith(
                                      color: AppColors.of(
                                        context,
                                      ).textSecondary,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...filtered.map((summary) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: RecentSummaryCard(summary: summary),
                        );
                      }),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
