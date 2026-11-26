import '../models/study_plan_model.dart';

/// Configuration for the deterministic study workload calculation.
/// Centralizes all thresholds to allow future tuning without modifying UI logic.
class StudyWorkloadConfig {
  /// Target number of words to cover per study day.
  final int wordsPerStudyDay;

  /// Fallback number of pages to cover per study day if word count is unavailable.
  final int pagesPerStudyDay;

  /// Minimum recommended study days.
  final int minDays;

  /// Maximum recommended study days.
  final int maxDays;

  /// Ratio threshold below which a selected duration triggers an intensity warning.
  final double shortWarningRatio;

  const StudyWorkloadConfig({
    this.wordsPerStudyDay = 2500,
    this.pagesPerStudyDay = 10,
    this.minDays = 1,
    this.maxDays = 90,
    this.shortWarningRatio = 0.5,
  });
}

/// Output recommendation from [StudyWorkloadEstimator].
class StudyWorkloadRecommendation {
  final int recommendedDays;
  final DateTime startDate;
  final DateTime endDate;
  final String reason;
  final int wordCount;
  final int pageCount;
  final int topicCount;
  final StudyWorkloadConfig config;

  const StudyWorkloadRecommendation({
    required this.recommendedDays,
    required this.startDate,
    required this.endDate,
    required this.reason,
    required this.wordCount,
    required this.pageCount,
    required this.topicCount,
    required this.config,
  });

  /// Checks whether a selected duration is significantly shorter than recommended.
  bool isShortPeriod(int selectedDays) {
    if (recommendedDays <= 3) return false;
    return selectedDays < (recommendedDays * config.shortWarningRatio).round();
  }

  /// Human-readable warning message when the user picks a very short duration.
  String shortPeriodWarning(int selectedDays) {
    return 'This is a large document for a $selectedDays-day plan. Notifications may be more intensive.';
  }
}

/// Deterministic, domain-agnostic workload estimator that recommends
/// a realistic study duration based on uploaded document workload.
class StudyWorkloadEstimator {
  final StudyWorkloadConfig config;

  const StudyWorkloadEstimator({
    this.config = const StudyWorkloadConfig(),
  });

  /// Default singleton instance.
  static const StudyWorkloadEstimator standard = StudyWorkloadEstimator();

  /// Estimates recommended study days based on document metrics.
  StudyWorkloadRecommendation estimate({
    int? wordCount,
    int? pageCount,
    int? topicCount,
    Set<LearningMode>? learningModes,
    int? fileSize,
    String? extractedText,
    DateTime? baseDate,
  }) {
    // 1. Resolve word count (Primary signal)
    int resolvedWords = wordCount ?? 0;
    if (resolvedWords <= 0 && extractedText != null && extractedText.isNotEmpty) {
      resolvedWords = _countWords(extractedText);
    }

    // 2. Resolve page count (Fallback signal)
    int resolvedPages = pageCount ?? 0;
    if (resolvedPages <= 0) {
      if (resolvedWords > 0) {
        resolvedPages = (resolvedWords / 300).ceil().clamp(1, 9999);
      } else if (fileSize != null && fileSize > 0) {
        // Fallback rough estimate from file size: ~40KB per page
        resolvedPages = (fileSize / (40 * 1024)).ceil().clamp(1, 9999);
        resolvedWords = resolvedPages * 280;
      } else {
        resolvedPages = 10;
        resolvedWords = 2500;
      }
    } else if (resolvedWords <= 0) {
      resolvedWords = resolvedPages * 300;
    }

    // 3. Resolve topic count
    final resolvedTopics = topicCount != null && topicCount > 0 ? topicCount : 4;

    // 4. Calculate raw days based on words or pages
    double rawDays;
    if (resolvedWords > 0) {
      rawDays = resolvedWords / config.wordsPerStudyDay;
    } else {
      rawDays = resolvedPages / config.pagesPerStudyDay;
    }

    // Factor in multiple learning modes (Quiz + Flashcards + Summary etc.)
    final modes = learningModes ?? {};
    if (modes.length > 1) {
      final modeMultiplier = 1.0 + ((modes.length - 1) * 0.12);
      rawDays *= modeMultiplier;
    }

    // Ensure not more than 2 major topics are crammed per day for thorough retention
    final topicMinDays = (resolvedTopics / 2.5).ceil();
    if (rawDays < topicMinDays) {
      rawDays = (rawDays + topicMinDays) / 2;
    }

    int recommended = rawDays.round();

    // Small document guarantee (~10 pages -> 2 to 3 days)
    if (resolvedPages <= 15 && recommended < 2) {
      recommended = 2;
    }

    // Clamp to config limits
    recommended = recommended.clamp(config.minDays, config.maxDays);

    // Snap to standard presets if very close
    if (recommended >= 6 && recommended <= 8) {
      recommended = 7; // 1 Week
    } else if (recommended >= 12 && recommended <= 16) {
      recommended = 14; // 2 Weeks
    } else if (recommended >= 26 && recommended <= 34) {
      recommended = 30; // 1 Month
    }

    // Compute dates (inclusive)
    final now = baseDate ?? DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(Duration(days: recommended - 1));

    // Formulate human-readable reason
    final reason = _buildReason(resolvedWords, resolvedPages, resolvedTopics);

    return StudyWorkloadRecommendation(
      recommendedDays: recommended,
      startDate: start,
      endDate: end,
      reason: reason,
      wordCount: resolvedWords,
      pageCount: resolvedPages,
      topicCount: resolvedTopics,
      config: config,
    );
  }

  static int _countWords(String text) {
    return text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  }

  static String _formatNumber(int number) {
    final str = number.toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) {
        buffer.write(',');
      }
    }
    return buffer.toString().split('').reversed.join('');
  }

  static String _buildReason(int words, int pages, int topics) {
    if (words > 0 && topics > 0) {
      return 'Based on approximately ${_formatNumber(words)} words across $topics topics.';
    } else if (words > 0) {
      return 'Based on approximately ${_formatNumber(words)} words across $pages pages.';
    } else {
      return 'Based on approximately $pages pages across $topics topics.';
    }
  }
}
