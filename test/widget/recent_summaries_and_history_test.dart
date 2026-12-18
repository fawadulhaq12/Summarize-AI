import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:summarizeai/app/router/route_names.dart';
import 'package:summarizeai/app/router/route_paths.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/features/dashboard/presentation/widgets/recent_summaries_section.dart';
import 'package:summarizeai/features/summarizer/data/repositories/mock_summarizer_repository.dart';
import 'package:summarizeai/features/summarizer/presentation/providers/summary_provider.dart';
import 'package:summarizeai/features/summarizer/presentation/screens/generated_summary_screen.dart';
import 'package:summarizeai/features/summarizer/presentation/screens/summary_history_screen.dart';

void main() {
  group('Recent Summaries & Summary History Navigation Tests', () {
    testWidgets(
      'RecentSummariesSection displays ONLY 1 latest summary and navigates to SummaryHistory on View All',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const Scaffold(
                body: SingleChildScrollView(
                  child: RecentSummariesSection(),
                ),
              ),
            ),
            GoRoute(
              path: RoutePaths.summaryHistory,
              name: RouteNames.summaryHistory,
              builder: (context, state) => const SummaryHistoryScreen(),
            ),
            GoRoute(
              path: RoutePaths.generatedSummary,
              name: RouteNames.generatedSummary,
              builder: (context, state) =>
                  GeneratedSummaryScreen(documentId: state.pathParameters['id'] ?? 'doc-1'),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [summarizerRepositoryProvider.overrideWithValue(MockSummarizerRepository())],
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Verify RecentSummariesSection header
        expect(find.text('Recent Summaries'), findsOneWidget);
        expect(find.text('AI Synthesized'), findsOneWidget);
        expect(find.text('View All'), findsOneWidget);

        // 2. Exactly 1 RecentSummaryCard should be rendered
        expect(find.byType(RecentSummaryCard), findsOneWidget);
        expect(find.text('Machine Learning Foundations.pdf'), findsOneWidget);
        // The second older summary should NOT be rendered on main feed
        expect(
          find.text('Clinical Pharmacology & Therapeutics.pdf'),
          findsNothing,
        );

        // 3. Tap View All
        await tester.tap(find.text('View All'));
        await tester.pumpAndSettle();

        // 4. Now on Summary History screen, both summaries must be rendered
        expect(find.text('Summary History'), findsOneWidget);
        expect(find.text('All Synthesized Summaries'), findsOneWidget);
        expect(find.text('2 total summaries generated'), findsOneWidget);
        expect(find.text('Machine Learning Foundations.pdf'), findsOneWidget);
        expect(
          find.text('Clinical Pharmacology & Therapeutics.pdf'),
          findsOneWidget,
        );

        // 5. Tapping any summary inside Summary History opens Generated Summary
        await tester.tap(find.text('Machine Learning Foundations.pdf'));
        await tester.pumpAndSettle();

        expect(find.byType(GeneratedSummaryScreen), findsOneWidget);
      },
    );

    testWidgets('SummaryHistoryScreen filters by search and saved status', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [summarizerRepositoryProvider.overrideWithValue(MockSummarizerRepository())],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const SummaryHistoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Machine Learning Foundations.pdf'), findsOneWidget);
      expect(
        find.text('Clinical Pharmacology & Therapeutics.pdf'),
        findsOneWidget,
      );

      // Search for "Pharmacology"
      await tester.enterText(find.byType(TextField), 'Pharmacology');
      await tester.pumpAndSettle();

      expect(find.text('Machine Learning Foundations.pdf'), findsNothing);
      expect(
        find.text('Clinical Pharmacology & Therapeutics.pdf'),
        findsOneWidget,
      );

      // Clear search
      await tester.tap(find.byIcon(Icons.clear_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Machine Learning Foundations.pdf'), findsOneWidget);

      // Filter Saved Only (sample1 is saved: true, sample2 is saved: false)
      await tester.tap(find.text('Saved Only'));
      await tester.pumpAndSettle();

      expect(find.text('Machine Learning Foundations.pdf'), findsOneWidget);
      expect(
        find.text('Clinical Pharmacology & Therapeutics.pdf'),
        findsNothing,
      );
    });
  });
}
