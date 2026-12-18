import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_spacing.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/core/widgets/app_button.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_recommendation.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';
import 'package:summarizeai/features/study_plan/presentation/widgets/study_recommendation_card.dart';

final _draft = studyPlanSetupNotifierProvider(null);

Map<String, dynamic> fixture(
  StudyRecommendationKey key,
  DateTime start, {
  int duration = 2,
  int words = 740,
  int? topics,
  String complexity = 'Moderate',
  int interval = 37,
  int dailyMaximum = 2,
}) {
  final end = DateTime(start.year, start.month, start.day + duration - 1);
  return {
    'source_id': key.sourceId,
    'content_type': key.mode.name,
    'analysis': {
      'word_count': words,
      'topic_count': topics,
      'complexity': complexity,
    },
    'explanation': '$words extracted words, estimated moderate complexity.',
    'assumptions': ['Basic text analysis.', 'Editable default window.'],
    'recommendation': {
      'duration_days': duration,
      'start_date': start.toIso8601String().split('T').first,
      'end_date': end.toIso8601String().split('T').first,
      'weekdays': {
        for (var i = 0; i < duration; i++)
          DateTime(start.year, start.month, start.day + i).weekday,
      }.toList(),
      'window_start': 600,
      'window_end': 720,
      'interval': interval,
      'frequency': dailyMaximum,
      'items_per_session': key.mode == LearningMode.summary ? 1 : 2,
      'session_count': duration * 2,
      'session_times': [
        for (var i = 0; i < duration; i++)
          for (final hour in [11, 12])
            DateTime(
              start.year,
              start.month,
              start.day + i,
              hour,
            ).toUtc().toIso8601String(),
      ],
    },
  };
}

void viewport(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 1250);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

ProviderContainer scope(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(StudyPlanSetupScreen)),
);

Future<void> openStep3(
  WidgetTester tester, {
  required List<Override> overrides,
  bool dark = false,
}) => tester.pumpWidget(
  ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      home: const StudyPlanSetupScreen(initialStep: 2),
    ),
  ),
);

void chooseSource(
  StudyPlanSetupNotifier notifier,
  String id,
  LearningMode mode,
) {
  notifier
    ..setDocument(id: id, title: 'Course notes', topics: ['Concept'])
    ..selectContentType(mode);
}

Future<void> tapStep(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  for (final (width, scale, days, words, topics, complexity, interval, maximum)
      in [
        (320.0, 1.0, 1, 451, 6, 'Simple', 15, 2),
        (320.0, 1.6, 1, 451, 6, 'Simple', 15, 2),
        (360.0, 1.3, 3, 1600, 7, 'Moderate', 30, 3),
        (390.0, 1.0, 14, 10850, 18, 'Complex', 120, 4),
        (430.0, 1.6, 7, 4810, null, 'Moderate', 60, 3),
      ]) {
    testWidgets('recommendation is readable at $width px and $scale text scale', (
      tester,
    ) async {
      viewport(tester, width);
      final start = DateTime(2032, 5, 4);
      final recommendation = StudyRecommendation.fromJson(
        fixture(
          (sourceId: 'source', mode: LearningMode.quiz),
          start,
          duration: days,
          words: words,
          topics: topics,
          complexity: complexity,
          interval: interval,
          dailyMaximum: maximum,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: width == 430 ? AppTheme.darkTheme : AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: AppSpacing.horizontalLg,
              child: StudyRecommendationCard(
                recommendation: recommendation,
                loading: false,
                applied: false,
                onApply: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byType(StudyRecommendationCard);
      Finder inCard(Finder finder) =>
          find.descendant(of: card, matching: finder);
      final localizations = MaterialLocalizations.of(tester.element(card));
      final end = DateTime(start.year, start.month, start.day + days - 1);
      final dateRange = days == 1
          ? localizations.formatShortMonthDay(start)
          : '${localizations.formatShortMonthDay(start)} – ${localizations.formatShortMonthDay(end)}';
      expect(inCard(find.text('Recommended Study Plan')), findsOneWidget);
      expect(
        inCard(find.text(days == 1 ? '1 day' : '$days days')),
        findsOneWidget,
      );
      expect(inCard(find.text(dateRange)), findsOneWidget);
      expect(inCard(find.text('10:00 AM – 12:00 PM')), findsOneWidget);
      expect(inCard(find.text('$interval min')), findsOneWidget);
      expect(inCard(find.text('Maximum per day')), findsOneWidget);
      expect(inCard(find.text('Feasible sessions')), findsOneWidget);
      expect(inCard(find.text('$maximum')), findsWidgets);
      expect(inCard(find.text('${days * 2}')), findsWidgets);
      expect(
        inCard(
          find.text('${localizations.formatDecimal(words)} extracted words'),
        ),
        findsOneWidget,
      );
      expect(
        inCard(find.textContaining(' topics')),
        topics == null ? findsNothing : findsOneWidget,
      );
      expect(
        inCard(find.text('Estimated ${complexity.toLowerCase()} complexity')),
        findsOneWidget,
      );
      expect(inCard(find.text('Editable default window.')), findsNothing);
      final cardRect = tester.getRect(card);
      final button = inCard(find.byType(AppButton));
      final buttonRect = tester.getRect(button);
      final metrics = tester.getRect(inCard(find.text('Time window')));
      expect(
        buttonRect.left - cardRect.left,
        closeTo(cardRect.right - buttonRect.right, 0.01),
      );
      expect(buttonRect.left, metrics.left);
      expect(
        buttonRect.top,
        greaterThan(
          tester
              .getBottomLeft(inCard(find.text('Why this recommendation?')))
              .dy,
        ),
      );
      if (scale == 1) {
        final intervalPosition = tester.getTopLeft(
          inCard(find.text('Interval')),
        );
        expect(intervalPosition.dy, metrics.top);
        expect(intervalPosition.dx, greaterThan(metrics.left));
      }
      if (width == 320 && scale > 1) {
        final intervalPosition = tester.getTopLeft(
          inCard(find.text('Interval')),
        );
        expect(intervalPosition.dx, metrics.left);
        expect(intervalPosition.dy, greaterThan(metrics.top));
      }
      await tapStep(tester, 'Why this recommendation?');
      expect(inCard(find.text('Editable default window.')), findsOneWidget);
      expect(inCard(find.text('2 learning items per session')), findsOneWidget);
      expect(inCard(find.textContaining('Study days:')), findsOneWidget);
      await tapStep(tester, 'Why this recommendation?');
      expect(inCard(find.text('Editable default window.')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final (mode, width) in [
    (LearningMode.quiz, 390.0),
    (LearningMode.flashcards, 900.0),
    (LearningMode.summary, 390.0),
    (LearningMode.keyPoints, 900.0),
  ]) {
    testWidgets(
      'explicit ${mode.name} recommendation applies at ${width.toInt()} px',
      (tester) async {
        viewport(tester, width);
        final now = DateTime(2032, 5, 2, 6);
        final start = DateTime(2032, 5, 4);
        final calls = <RequestOptions>[];
        final dio = Dio()
          ..interceptors.add(
            InterceptorsWrapper(
              onRequest: (options, handler) {
                calls.add(options);
                final data = fixture((sourceId: 'source', mode: mode), start);
                handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: data,
                  ),
                );
              },
            ),
          );
        await openStep3(
          tester,
          dark: width > 500,
          overrides: [
            studyClockProvider.overrideWithValue(() => now),
            studyRecommendationTimezoneProvider.overrideWithValue(
              () async => 'Asia/Kathmandu',
            ),
            studyPlanApiProvider.overrideWithValue(
              ApiStudyPlanRepository(DioClient(dio: dio)),
            ),
          ],
        );
        final providers = scope(tester);
        final longName = '${List.filled(12, 'Long course name').join(' ')}.pdf';
        providers.read(_draft.notifier)
          ..setDocument(id: 'source', fileName: longName, topics: ['Concept'])
          ..selectContentType(mode);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        final title = tester.widget<Text>(find.textContaining(longName));
        expect(title.overflow, TextOverflow.ellipsis);
        expect(find.textContaining('740 extracted words'), findsWidgets);
        expect(calls.single.path, '/study-plans/sources/source/recommendation');
        expect(calls.single.data, containsPair('content_type', mode.name));
        expect(calls.single.data, containsPair('timezone', 'Asia/Kathmandu'));
        expect(providers.read(_draft).startDate, isNull);
        expect(providers.read(_draft).maxNotifications, 3);
        expect(find.text('Applied'), findsNothing);

        await tapStep(tester, 'Use Recommended');
        final applied = providers.read(_draft);
        expect(applied.startDate, start);
        expect(applied.endDate, DateTime(2032, 5, 5));
        expect(applied.weekdays, {start.weekday, DateTime(2032, 5, 5).weekday});
        expect(applied.activeStartHour, 10);
        expect(applied.activeEndHour, 12);
        expect(applied.intervalMinutes, 37);
        expect(applied.customIntervalUnit, StudyIntervalUnit.minutes);
        expect(applied.maxNotifications, 2);
        expect(applied.itemsPerSession, mode == LearningMode.summary ? 1 : 2);
        expect(find.text('Applied'), findsOneWidget);
        final footer = tester.getCenter(find.text('Continue')).dy;
        await tapStep(tester, 'Continue');
        await tapStep(tester, 'Continue');
        expect(find.textContaining('4 future sessions'), findsOneWidget);
        expect(tester.getCenter(find.text('Continue')).dy, footer);
        await tapStep(tester, 'Continue');
        expect(find.text('Step 6 of 7'), findsOneWidget);
        expect(tester.takeException(), isNull);
        for (var step = 0; step < 3; step++) {
          await tapStep(tester, 'Back');
        }
        expect(find.text('Applied'), findsOneWidget);
        expect(providers.read(_draft).startDate, start);
        expect(
          calls.every((item) => item.path.endsWith('/recommendation')),
          isTrue,
        );
        final overrideDate = start.add(const Duration(days: 8));
        final controller = providers.read(_draft.notifier);
        controller
          ..setDateRange(overrideDate, overrideDate)
          ..toggleWeekday(applied.weekdays.first)
          ..setActiveHours(
            startHour: 8,
            startMinute: 30,
            endHour: 12,
            endMinute: 15,
          )
          ..setIntervalMinutes(15)
          ..setMaxNotifications(1);
        switch (mode) {
          case LearningMode.quiz:
            controller.setQuizQuestionCount(3);
          case LearningMode.flashcards:
            controller.setFlashcardCount(3);
          case LearningMode.keyPoints:
            controller.setKeyPointCount(3);
          case LearningMode.summary:
            break;
        }
        await tester.pumpAndSettle();
        final manual = providers.read(_draft);
        expect(manual.totalDays, 1);
        expect(manual.startDate, overrideDate);
        expect(manual.endDate, overrideDate);
        expect(manual.weekdays, {applied.weekdays.last});
        expect(manual.activeStartHour, 8);
        expect(manual.activeStartMinute, 30);
        expect(manual.activeEndHour, 12);
        expect(manual.activeEndMinute, 15);
        expect(manual.intervalMinutes, 15);
        expect(manual.maxNotifications, 1);
        expect(manual.itemsPerSession, mode == LearningMode.summary ? 1 : 3);
        expect(find.text('Use Recommended'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('an unavailable suggestion still allows a manual plan', (
    tester,
  ) async {
    viewport(tester, 360);
    final now = DateTime(2032, 5, 2, 6);
    await openStep3(
      tester,
      overrides: [
        studyClockProvider.overrideWithValue(() => now),
        studyRecommendationProvider.overrideWith((ref, key) {
          final data = fixture(key, now, words: 451, topics: 6);
          data['recommendation'] = null;
          data['assumptions'] = [
            'Choose a longer period to cover all sections.',
          ];
          return StudyRecommendation.fromJson(data);
        }),
      ],
    );
    final providers = scope(tester);
    chooseSource(
      providers.read(_draft.notifier),
      'source',
      LearningMode.summary,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('No suggested schedule.'), findsOneWidget);
    final useRecommended = find.widgetWithText(AppButton, 'Use Recommended');
    expect(tester.widget<AppButton>(useRecommended).onPressed, isNull);
    await tapStep(tester, 'Why this recommendation?');
    expect(
      find.text('Choose a longer period to cover all sections.'),
      findsOneWidget,
    );
    await tapStep(tester, '1 Week');
    await tapStep(tester, 'Continue');
    expect(providers.read(_draft).totalDays, 7);
    expect(find.text('Step 4 of 7'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'manual choices survive arriving hints and a source or format change',
    (tester) async {
      viewport(tester, 520);
      final now = DateTime(2030, 8, 4, 7);
      final suggested = DateTime(2030, 8, 6);
      final manual = DateTime(2030, 8, 8);
      final response = Completer<StudyRecommendation>();
      final requests = <StudyRecommendationKey>[];
      await openStep3(
        tester,
        overrides: [
          studyClockProvider.overrideWithValue(() => now),
          studyRecommendationProvider.overrideWith((ref, key) {
            requests.add(key);
            if (key.sourceId == 'first') return response.future;
            return StudyRecommendation.fromJson(
              fixture(key, suggested, words: 915),
            );
          }),
        ],
      );
      final providers = scope(tester);
      final controller = providers.read(_draft.notifier);
      chooseSource(controller, 'first', LearningMode.quiz);
      controller
        ..setDateRange(manual, manual)
        ..setActiveHours(
          startHour: 11,
          startMinute: 0,
          endHour: 16,
          endMinute: 0,
        )
        ..setIntervalMinutes(30)
        ..setNotificationCountInput('2');
      await tester.pumpAndSettle();
      expect(find.textContaining('Analyzing'), findsOneWidget);
      response.complete(
        StudyRecommendation.fromJson(fixture(requests.single, suggested)),
      );
      await tester.pumpAndSettle();
      expect(providers.read(_draft).startDate, manual);
      expect(providers.read(_draft).maxNotifications, 2);
      chooseSource(controller, 'second', LearningMode.flashcards);
      await tester.pumpAndSettle();
      expect(find.textContaining('915 extracted words'), findsWidgets);
      expect(requests.map((key) => key.sourceId), ['first', 'second']);
      expect(providers.read(_draft).startDate, manual);
      expect(providers.read(_draft).activeStartHour, 11);
      expect(providers.read(_draft).intervalMinutes, 30);
      expect(providers.read(_draft).maxNotifications, 2);
      await tapStep(tester, 'Continue');
      expect(find.text('Step 4 of 7'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('expired suggestion refreshes without applying its replacement', (
    tester,
  ) async {
    viewport(tester, 540);
    final today = DateTime(2032, 10, 5);
    final tomorrow = DateTime(2032, 10, 6);
    var now = DateTime(2032, 10, 5, 8);
    var requests = 0;
    await openStep3(
      tester,
      overrides: [
        studyClockProvider.overrideWithValue(() => now),
        studyRecommendationProvider.overrideWith((ref, key) {
          requests++;
          return StudyRecommendation.fromJson(
            fixture(key, requests == 1 ? today : tomorrow, duration: 1),
          );
        }),
      ],
    );
    final providers = scope(tester);
    chooseSource(providers.read(_draft.notifier), 'source', LearningMode.quiz);
    await tester.pumpAndSettle();
    now = DateTime(2032, 10, 5, 10, 3);
    await tester.pump(const Duration(seconds: 2));
    await tapStep(tester, 'Use Recommended');
    expect(requests, 2);
    expect(providers.read(_draft).startDate, isNull);
    await tapStep(tester, 'Use Recommended');
    expect(providers.read(_draft).startDate, tomorrow);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
