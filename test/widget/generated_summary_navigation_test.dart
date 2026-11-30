import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:summarizeai/app/router/route_names.dart';
import 'package:summarizeai/features/action_items/presentation/screens/action_items_screen.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_model.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_source.dart';
import 'package:summarizeai/features/summarizer/presentation/providers/summary_provider.dart';
import 'package:summarizeai/features/summarizer/presentation/screens/generated_summary_screen.dart';

void main() {
  group('GeneratedSummaryScreen Direct Navigation Tests', () {
    final mockSummary = SummaryModel(
      id: 'sum-101',
      documentId: 'doc-ai-101',
      documentTitle: 'Deep Learning and Neural Architecture.pptx',
      summaryType: SummaryType.detailedSummary,
      summaryLength: SummaryLength.medium,
      content:
          'Deep learning systems utilize layered representations to extract high-level feature abstractions directly from training distributions.',
      keyPoints: [
        'Convolutional networks excel at visual classification.',
        'Residual connections prevent vanishing gradient degradation.',
        'Attention mechanisms dynamically weight sequence tokens.',
      ],
      definitions: [
        DefinitionItem(
          term: 'Backpropagation',
          definition:
              'Gradient computation algorithm optimizing network weights via chain rule.',
        ),
      ],
      sourceReferences: ['Slide 1 to 17'],
      createdAt: DateTime.now(),
      sourceType: SummarySourceType.document,
    );

    Widget createTestAppWithGoRouter() {
      final router = GoRouter(
        initialLocation: '/summary/doc-ai-101',
        routes: [
          GoRoute(
            path: '/summary/:id',
            name: RouteNames.generatedSummary,
            builder: (context, state) =>
                const GeneratedSummaryScreen(documentId: 'doc-ai-101'),
          ),
          GoRoute(
            path: '/study-plan-setup',
            name: RouteNames.studyPlanSetup,
            builder: (context, state) {
              final extra = state.extra as Map<String, dynamic>?;
              final step = extra?['step'] as int? ?? 0;
              final title = extra?['title'] as String?;
              return Scaffold(
                body: Column(
                  children: [
                    Text('Landed on Study Plan Setup Step $step'),
                    if (title != null) Text('Preloaded: $title'),
                  ],
                ),
              );
            },
          ),
          GoRoute(
            path: '/action-items/:id',
            name: RouteNames.actionItems,
            builder: (context, state) {
              final extra = state.extra as Map<String, dynamic>?;
              final title = extra?['title'] as String?;
              final points = extra?['keyPoints'] as List<String>?;
              return Scaffold(
                body: Column(
                  children: [
                    const Text('Landed on Action Items Screen'),
                    if (title != null) Text('Tasks Title: $title'),
                    if (points != null) Text('Points Count: ${points.length}'),
                  ],
                ),
              );
            },
          ),
        ],
      );

      return ProviderScope(
        overrides: [
          summaryGenerationNotifierProvider.overrideWith((ref) {
            final notifier = SummaryGenerationNotifier(ref);
            notifier.state = SummaryGenerationState(
              isLoading: false,
              summary: mockSummary,
            );
            return notifier;
          }),
        ],
        child: MaterialApp.router(
          routerConfig: router,
        ),
      );
    }

    testWidgets(
      'Tapping Schedule Notifications routes directly to post-upload configuration step with preloaded data',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(createTestAppWithGoRouter());
        await tester.pumpAndSettle();

        // Verify summary screen is visible
        expect(find.text('Generated Summary'), findsOneWidget);
        expect(find.text('Schedule Notifications'), findsOneWidget);

        // Tap Schedule Notifications
        await tester.tap(find.text('Schedule Notifications'));
        await tester.pumpAndSettle();

        // Verify direct landing on Step 1 configuration without returning to upload screen
        expect(
          find.text('Landed on Study Plan Setup Step 1'),
          findsOneWidget,
        );
        expect(
          find.text('Preloaded: Deep Learning and Neural Architecture.pptx'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Tapping Convert to Tasks routes directly to Task creation / Action Items with key points pre-populated',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(createTestAppWithGoRouter());
        await tester.pumpAndSettle();

        // Verify summary screen is visible
        expect(find.text('Convert to Tasks'), findsOneWidget);

        // Tap Convert to Tasks
        await tester.tap(find.text('Convert to Tasks'));
        await tester.pumpAndSettle();

        // Verify landing on Action Items task creation screen with pre-populated points
        expect(find.text('Landed on Action Items Screen'), findsOneWidget);
        expect(
          find.text('Tasks Title: Deep Learning and Neural Architecture.pptx'),
          findsOneWidget,
        );
        expect(find.text('Points Count: 3'), findsOneWidget);
      },
    );
  });
}
