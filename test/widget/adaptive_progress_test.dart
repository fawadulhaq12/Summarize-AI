import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_progress_provider.dart';

void main() {
  for (final width in [320.0, 430.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'actual daily metrics and weak topics fit at $width dark=$dark',
        (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 950));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                studyProgressProvider.overrideWith(
                  (ref, date) async => {
                    'daily': {
                      'scheduled': 7,
                      'completed': 3,
                      'remaining': 3,
                      'missed': 1,
                      'completion_percentage': 43,
                      'correct': 8,
                      'incorrect': 2,
                      'quiz_accuracy': 80,
                      'flashcards': 12,
                      'summaries': 1,
                      'key_points': 4,
                    },
                    'weak_topics': [
                      {
                        'topic':
                            'A long source-based concept requiring practice',
                        'title': 'Academic source',
                        'incorrect': 2,
                        'attempts': 3,
                        'plan_id': 'plan',
                        'session_id': null,
                      },
                    ],
                  },
                ),
              ],
              child: MaterialApp(
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                home: const AnalyticsScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('43% completed'), findsOneWidget);
          expect(find.text('80%'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('A long source-based concept requiring practice'),
            180,
          );
          expect(
            find.text('Academic source · 2 incorrect of 3 recent answers'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
