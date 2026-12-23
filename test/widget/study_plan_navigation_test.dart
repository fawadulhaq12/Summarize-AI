import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:summarizeai/app/router/route_names.dart';
import 'package:summarizeai/app/theme/app_colors.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/services/document_picker_service.dart';
import 'package:summarizeai/core/widgets/app_back_button.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/data/repositories/mock_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_recommendation.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';

final _headerBack = find.byTooltip('Back');
final _continue = find.widgetWithText(FilledButton, 'Continue');
final _draft = studyPlanSetupNotifierProvider(null);

Finder _step(int number) => find.text('Step $number of 7');

class _OriginalMaterialRepository extends MockStudyPlanRepository {
  @override
  Future<StudyPlanModel?> getStudyPlanForDocument(String documentId) async =>
      StudyPlanModel(id: 'draft', documentId: documentId, documentTitle: 'Original notes');
}

Future<GoRouter> _openWizard(
  WidgetTester tester, {
  int initialStep = 0,
  bool directEntry = false,
  bool browser = false,
  bool fromSummary = false,
  ThemeMode themeMode = ThemeMode.light,
  void Function(RouteInformation)? capturePrevious,
  Future<DocumentPickerResult> Function()? pickDocument,
}) async {
  final router = GoRouter(
    initialLocation: directEntry ? '/wizard' : '/',
    routes: [
      GoRoute(
        path: '/',
        name: RouteNames.study,
        builder: (_, _) => Scaffold(
          body: Text(fromSummary ? 'Generated summary' : 'Planner overview'),
        ),
      ),
      GoRoute(
        path: '/wizard',
        onExit: browser ? StudyPlanSetupScreen.onBrowserRouteExit : null,
        builder: (_, state) => StudyPlanSetupScreen(
          key: StudyPlanSetupScreen.routeKey(state),
          initialStep: initialStep,
          documentId: fromSummary ? 'original-document' : null,
          summaryId: fromSummary ? 'generated-summary' : null,
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (fromSummary)
          studyPlanRepositoryProvider.overrideWithValue(_OriginalMaterialRepository()),
        studyClockProvider.overrideWithValue(() => DateTime(2031, 5, 3)),
        studyRecommendationProvider.overrideWith((ref, key) async {
          return StudyRecommendation.fromJson({
            'source_id': key.sourceId,
            'content_type': key.mode.name,
            'analysis': {'word_count': 300},
            'explanation': 'Manual scheduling is available.',
            'assumptions': [],
          });
        }),
        if (pickDocument != null)
          studyMaterialPickerProvider.overrideWithValue(pickDocument),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (!directEntry) {
    capturePrevious?.call(
      router.routeInformationParser.restoreRouteInformation(
        router.routerDelegate.currentConfiguration,
      )!,
    );
    router.push<void>('/wizard');
    await tester.pumpAndSettle();
  }
  return router;
}

ProviderContainer _container(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(StudyPlanSetupScreen)),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Back returns from format to Generated Summary when its original source is reused', (
    tester,
  ) async {
    await _openWizard(tester, initialStep: 1, fromSummary: true);
    expect(_step(2), findsOneWidget);
    expect(_step(1), findsNothing);
    final original = studyPlanSetupNotifierProvider('original-document');
    expect(_container(tester).read(original).documentId, 'original-document');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Generated summary'), findsOneWidget);
    expect(find.text('Discard changes?'), findsNothing);
  });

  testWidgets('repeated taps on the Step 7 header Back button move one step', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyClockProvider.overrideWithValue(() => DateTime(2031, 5, 3)),
        ],
        child: const MaterialApp(home: StudyPlanSetupScreen(initialStep: 6)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Step 7 of 7'), findsOneWidget);
    final back = _headerBack;
    for (var tap = 0; tap < 10; tap++) {
      await tester.tap(back);
    }
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Step 6 of 7'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final mode in LearningMode.values) {
    testWidgets(
      '${mode.label} keeps its draft across all seven dark-mode steps',
      (tester) async {
        await _openWizard(tester, themeMode: ThemeMode.dark);
        expect(Theme.of(tester.element(_step(1))).brightness, Brightness.dark);
        final container = _container(tester);
        final notifier = container.read(_draft.notifier);
        notifier.setDocument(
          id: 'source',
          title: 'Astronomy notes',
          topics: ['Orbital motion', 'Shadows'],
        );
        await tester.pump();
        await _tap(tester, _continue);
        expect(_step(2), findsOneWidget);
        await tester.ensureVisible(find.text(mode.label));
        await _tap(tester, find.text(mode.label));
        notifier
          ..setDateRange(DateTime(2031, 5, 4), DateTime(2031, 5, 6))
          ..toggleWeekday(DateTime.monday)
          ..setActiveHours(
            startHour: 9,
            startMinute: 15,
            endHour: 14,
            endMinute: 0,
          )
          ..selectCustomInterval()
          ..setCustomIntervalInput('40')
          ..setNotificationCountInput('2')
          ..toggleTopic('Shadows');
        switch (mode) {
          case LearningMode.quiz:
            notifier
              ..setQuizQuestionCount(4)
              ..setQuizDifficulty('Hard');
          case LearningMode.flashcards:
            notifier.setFlashcardCount(4);
          case LearningMode.summary:
            notifier.setSummaryLength('Detailed');
          case LearningMode.keyPoints:
            notifier.setKeyPointCount(4);
        }
        final configured = container.read(_draft);
        await tester.pump();
        for (var number = 3; number <= 7; number++) {
          await _tap(tester, _continue);
          expect(_step(number), findsOneWidget);
          expect(
            Theme.of(tester.element(_step(number))).scaffoldBackgroundColor,
            AppColors.darkBackground,
          );
          expect(tester.takeException(), isNull);
        }
        expect(_continue, findsNothing);
        for (var number = 6; number >= 1; number--) {
          expect(_headerBack, findsOneWidget);
          expect(find.text('Back'), findsNothing);
          await _tap(tester, _headerBack);
          expect(_step(number), findsOneWidget);
          expect(container.read(_draft), same(configured));
          expect(find.byType(AlertDialog), findsNothing);
        }
        expect(find.text('Astronomy notes'), findsOneWidget);
        for (var number = 2; number <= 7; number++) {
          await _tap(tester, _continue);
          expect(_step(number), findsOneWidget);
        }
        expect(container.read(_draft), same(configured));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'rapid mixed actions ignore stale callbacks and permit the next transition',
    (tester) async {
      await _openWizard(tester, initialStep: 1);
      final container = _container(tester);
      final notifier = container.read(_draft.notifier);
      notifier
        ..setDocument(id: 'source', topics: ['Orbits'])
        ..selectContentType(LearningMode.quiz)
        ..setDateRange(DateTime(2031, 5, 4), DateTime(2031, 5, 5));
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await tester.tap(_continue);
        await tester.tap(_headerBack);
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(_step(3), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        final continueFromStep3 = tester
            .widget<FilledButton>(_continue)
            .onPressed!;
        await _tap(tester, _headerBack);
        expect(_step(2), findsOneWidget);
        continueFromStep3();
        await tester.pump();
        expect(_step(2), findsOneWidget);
        await _tap(tester, _continue);
        expect(_step(3), findsOneWidget);
      }
      await _tap(tester, _continue);
      expect(_step(4), findsOneWidget);
      notifier.setActiveHours(
        startHour: 15,
        startMinute: 0,
        endHour: 15,
        endMinute: 0,
      );
      await tester.pump();
      expect(tester.widget<FilledButton>(_continue).onPressed, isNull);
      notifier.setActiveHours(
        startHour: 9,
        startMinute: 0,
        endHour: 16,
        endMinute: 0,
      );
      await tester.pump();
      await _tap(tester, _continue);
      expect(_step(5), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'system Back steps back and asks once before discarding a draft',
    (tester) async {
      final router = await _openWizard(tester, initialStep: 1);
      final container = _container(tester);
      container
          .read(_draft.notifier)
          .setDocument(id: 'source', topics: ['Orbits']);
      final draft = container.read(_draft);
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_step(1), findsOneWidget);
      final header = tester
          .widget<AppBackButton>(find.byType(AppBackButton))
          .onPressed!;
      for (var i = 0; i < 10; i++) {
        header();
      }
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await _tap(tester, find.text('Keep Editing'));
      expect(_step(1), findsOneWidget);
      expect(container.read(_draft), same(draft));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Discard'));
      expect(find.text('Planner overview'), findsOneWidget);
      expect(router.canPop(), isFalse);
      router.push<void>('/wizard');
      await tester.pumpAndSettle();
      expect(_step(2), findsOneWidget);
      final reopened = _container(tester).read(_draft);
      expect(reopened.id, isNot(draft.id));
      expect(reopened.documentId, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (initial, expected) in [(-99, 1), (99, 7)]) {
    testWidgets('invalid starting index $initial renders Step $expected', (
      tester,
    ) async {
      await _openWizard(tester, initialStep: initial, directEntry: true);
      expect(_step(expected), findsOneWidget);
      await _tap(tester, _headerBack);
      expect(
        expected == 1 ? find.text('Planner overview') : _step(6),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('browser route history backs through the wizard then exits', (
    tester,
  ) async {
    late RouteInformation previous;
    final router = await _openWizard(
      tester,
      initialStep: 6,
      browser: true,
      capturePrevious: (information) => previous = information,
    );
    final container = _container(tester);
    container
        .read(_draft.notifier)
        .setDocument(id: 'source', topics: ['Orbits']);
    final draft = container.read(_draft);
    await tester.pump();
    for (var number = 6; number >= 1; number--) {
      await router.routeInformationProvider.didPushRouteInformation(previous);
      await tester.pumpAndSettle();
      expect(_step(number), findsOneWidget);
      expect(container.read(_draft), same(draft));
    }
    await router.routeInformationProvider.didPushRouteInformation(previous);
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await _tap(tester, find.text('Keep Editing'));
    expect(_step(1), findsOneWidget);
    await router.routeInformationProvider.didPushRouteInformation(previous);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Discard'));
    expect(find.text('Planner overview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Back waits for the file picker to return', (tester) async {
    final selection = Completer<DocumentPickerResult>();
    await _openWizard(tester, pickDocument: () => selection.future);
    await tester.ensureVisible(find.text('Browse files'));
    await _tap(tester, find.text('Browse files'));
    await tester.pump();
    await tester.tap(_headerBack);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(_step(1), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    selection.complete(const DocumentPickerResult(isCancelled: true));
    await tester.pumpAndSettle();
    await _tap(tester, _headerBack);
    expect(find.text('Planner overview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
