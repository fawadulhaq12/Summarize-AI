import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/core/widgets/app_button.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';

const _count = ValueKey('daily-notification-count');
const _custom = ValueKey('custom-interval-input');
const _unit = ValueKey('custom-interval-unit');
final _provider = studyPlanSetupNotifierProvider(null);
final _continue = find.widgetWithText(FilledButton, 'Continue');

Finder field(Key key) =>
    find.descendant(of: find.byKey(key), matching: find.byType(TextField));

Future<ProviderContainer> openFrequency(
  WidgetTester tester, {
  required DateTime Function() clock,
  required DateTime start,
  required DateTime end,
  bool dark = false,
  double scale = 1,
}) async {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (request, handler) {
        handler.reject(DioException(requestOptions: request));
      },
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        studyClockProvider.overrideWithValue(clock),
        studyPlanApiProvider.overrideWithValue(
          ApiStudyPlanRepository(DioClient(dio: dio)),
        ),
      ],
      child: MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const StudyPlanSetupScreen(initialStep: 4),
      ),
    ),
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(StudyPlanSetupScreen)),
  );
  container.read(_provider.notifier)
    ..setDateRange(start, end)
    ..selectContentType(LearningMode.quiz)
    ..setDocument(id: 'source', title: 'Notes', topics: ['Concept']);
  await tester.pumpAndSettle();
  return container;
}

bool enabled(WidgetTester tester) =>
    tester.widget<FilledButton>(_continue).onPressed != null;

void main() {
  for (final (size, dark) in [
    (const Size(390, 900), false),
    (const Size(900, 930), true),
  ]) {
    testWidgets('presets, custom inputs and compact count at ${size.width}px', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final date = DateTime(2028, 4, 14);
      final providers = await openFrequency(
        tester,
        clock: () => date.subtract(const Duration(days: 1)),
        start: date,
        end: date,
        dark: dark,
      );
      StudyPlanModel plan() => providers.read(_provider);
      Finder option(String label) => find
          .ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.selected != null,
            ),
          )
          .first;
      final footer = tester.getRect(_continue);
      final countBox = tester.getRect(field(_count));
      final minus = tester.getRect(find.byIcon(Icons.remove_rounded));
      expect(minus.center.dy, countBox.center.dy);
      expect(
        tester.getCenter(find.byIcon(Icons.add_rounded)).dy,
        countBox.center.dy,
      );
      expect(tester.widget<TextField>(field(_count)).selectAllOnFocus, isTrue);
      expect(
        tester.widget<TextField>(field(_count)).keyboardType,
        TextInputType.number,
      );

      const options = [
        '10 min',
        '15 min',
        '30 min',
        '1 hour',
        'Custom interval',
      ];
      for (final (label, minutes) in [
        ('10 min', 10),
        ('15 min', 15),
        ('30 min', 30),
        ('1 hour', 60),
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(plan().intervalMinutes, minutes);
        expect(find.byKey(_custom), findsNothing);
        for (final optionLabel in options) {
          expect(
            tester.widget<Semantics>(option(optionLabel)).properties.selected,
            optionLabel == label,
          );
        }
      }
      await tester.tap(find.text('Custom interval'));
      await tester.pumpAndSettle();
      expect(find.text('Set interval'), findsOneWidget);
      await tester.enterText(field(_custom), '0');
      await tester.pumpAndSettle();
      expect(find.text('Enter 1 to 720 minutes.'), findsOneWidget);
      expect(plan().intervalMinutes, 60);
      await tester.enterText(field(_custom), '1');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Set interval'));
      await tester.pumpAndSettle();
      expect(plan().intervalMinutes, 1);
      expect(find.text('1 minute'), findsOneWidget);
      expect(enabled(tester), isTrue);
      expect(
        tester.widget<Semantics>(option('Custom interval')).properties.selected,
        isTrue,
      );
      expect(
        tester.widget<Semantics>(option('15 min')).properties.selected,
        isFalse,
      );
      await tester.tap(find.text('10 min'));
      await tester.pumpAndSettle();
      expect(find.byKey(_custom), findsNothing);
      expect(plan().intervalMinutes, 10);

      final count = field(_count);
      for (final text in [
        '',
        '-3',
        '2.5',
        'x',
        '0',
        '61',
        '9999999999999999999',
      ]) {
        await tester.enterText(count, '');
        await tester.enterText(count, text);
        await tester.pumpAndSettle();
        expect(plan().maxNotifications, 0);
        expect(enabled(tester), isFalse);
      }
      await tester.enterText(count, '7');
      await tester.pumpAndSettle();
      expect(plan().maxNotifications, 7);
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      expect(plan().maxNotifications, 8);
      expect(tester.widget<TextField>(count).controller!.text, '8');
      await tester.tap(find.byIcon(Icons.remove_rounded));
      await tester.pumpAndSettle();
      expect(plan().maxNotifications, 7);
      expect(tester.widget<TextField>(count).controller!.text, '7');
      expect(tester.getRect(count).size, countBox.size);
      expect(tester.getCenter(count).dx, countBox.center.dx);
      expect(tester.getRect(_continue), footer);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'confirms shortfall and keeps custom hours and maximum on review and Back',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final date = DateTime(2030, 1, 4);
      final providers = await openFrequency(
        tester,
        clock: () => date.subtract(const Duration(hours: 8)),
        start: date,
        end: date,
      );
      await tester.tap(find.text('Custom interval'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_unit));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hours').last);
      await tester.pumpAndSettle();
      await tester.enterText(field(_custom), '2');
      await tester.tap(find.text('Set interval'));
      await tester.pumpAndSettle();
      expect(providers.read(_provider).intervalMinutes, 120);
      expect(providers.read(_provider).maxNotifications, 3);
      expect(find.textContaining('2 planned reminders'), findsOneWidget);
      expect(providers.read(_provider).itemsPerSession, 1);
      expect(enabled(tester), isFalse);
      await tester.tap(find.text('Confirm 2 sessions'));
      await tester.pumpAndSettle();
      expect(enabled(tester), isTrue);
      await tester.tap(_continue);
      await tester.pumpAndSettle();
      await tester.tap(_continue);
      await tester.pumpAndSettle();
      expect(find.text('Review your plan'), findsOneWidget);
      expect(find.text('At least 2 hours apart'), findsNothing);
      expect(find.text('View all 2 reminders'), findsOneWidget);
      expect(find.text('Review opportunities'), findsNothing);
      expect(find.text('1 MCQ'), findsOneWidget);
      await tester.ensureVisible(find.text('View all 2 reminders'));
      await tester.tap(find.text('View all 2 reminders'));
      await tester.pumpAndSettle();
      expect(find.text('2 reminders'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('2 hours'), findsOneWidget);
      expect(tester.widget<TextField>(field(_count)).controller!.text, '3');
      expect(enabled(tester), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'one-minute interval starts at the next future minute and refreshes live',
    (tester) async {
      final date = DateTime(2030, 7, 2);
      var now = DateTime(2030, 7, 2, 14, 5, 30);
      final providers = await openFrequency(
        tester,
        clock: () => now,
        start: date,
        end: date,
      );
      providers.read(_provider.notifier)
        ..setActiveHours(
          startHour: 14,
          startMinute: 3,
          endHour: 14,
          endMinute: 8,
        )
        ..setCustomInterval(StudyIntervalUnit.minutes, '1')
        ..setMaxNotifications(3);
      await tester.pumpAndSettle();
      expect(find.text('3 planned reminders'), findsOneWidget);
      expect(find.text('1 study day'), findsOneWidget);
      expect(find.text('2 Jul · 2:06 PM'), findsOneWidget);
      expect(find.text('Coverage may be limited'), findsNothing);
      now = DateTime(2030, 7, 2, 14, 6);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('2 planned reminders'), findsOneWidget);
      expect(find.text('2 Jul · 2:07 PM'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'clock changes require confirmation again without changing the count',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final start = DateTime(2030, 7, 2);
      var now = DateTime(2030, 7, 2, 9, 9);
      final providers = await openFrequency(
        tester,
        clock: () => now,
        start: start,
        end: DateTime(2030, 7, 3),
      );
      providers.read(_provider.notifier)
        ..setActiveHours(
          startHour: 9,
          startMinute: 0,
          endHour: 10,
          endMinute: 0,
        )
        ..setMaxNotifications(4);
      await tester.pumpAndSettle();
      expect(find.textContaining('8 planned reminders'), findsOneWidget);
      now = DateTime(2030, 7, 2, 9, 30);
      await tester.pump(const Duration(seconds: 2));
      expect(find.textContaining('7 planned reminders'), findsOneWidget);
      expect(enabled(tester), isFalse);
      await tester.tap(find.text('Confirm 7 sessions'));
      await tester.pumpAndSettle();
      expect(enabled(tester), isTrue);
      now = DateTime(2030, 7, 2, 9, 31);
      await tester.pump(const Duration(seconds: 2));
      expect(find.textContaining('7 planned reminders'), findsOneWidget);
      expect(enabled(tester), isFalse);
      expect(providers.read(_provider).maxNotifications, 4);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final (width, scale, dark) in [
    (320.0, 2.0, true),
    (360.0, 1.7, false),
    (390.0, 1.4, true),
    (430.0, 1.0, false),
  ]) {
    testWidgets(
      'the full confirmation label fits at $width px and $scale text scale',
      (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final start = DateTime(2031, 4, 12);
        final providers = await openFrequency(
          tester,
          clock: () => DateTime(2031, 4, 11, 8),
          start: start,
          end: DateTime(2031, 4, 16),
          dark: dark,
          scale: scale,
        );
        final notifier = providers.read(_provider.notifier);
        for (final action in ['Continue']) {
          final text = find.text(action);
          final control = find.widgetWithText(FilledButton, action);
          final bounds = tester.getRect(control);
          final label = tester.getRect(text);
          expect(
            tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
            isFalse,
          );
          expect(bounds.contains(label.center), isTrue);
          expect(label.bottom, lessThanOrEqualTo(bounds.bottom));
        }
        notifier
          ..setActiveHours(
            startHour: 9,
            startMinute: 0,
            endHour: 10,
            endMinute: 30,
          )
          ..setIntervalMinutes(30)
          ..setMaxNotifications(4);
        await tester.pumpAndSettle();
        expect(enabled(tester), isFalse);
        final label = find.text('Confirm 15 sessions');
        await tester.ensureVisible(label);
        await tester.pumpAndSettle();
        final button = find.ancestor(
          of: label,
          matching: find.byType(AppButton),
        );
        final labelRect = tester.getRect(label);
        final buttonRect = tester.getRect(button);
        expect(
          tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
          isFalse,
        );
        final warningRow = find
            .ancestor(
              of: find.byIcon(Icons.warning_amber_rounded),
              matching: find.byType(Row),
            )
            .first;
        final warningRect = tester.getRect(warningRow);
        expect(buttonRect.left, closeTo(warningRect.left, 1));
        expect(buttonRect.right, closeTo(warningRect.right, 1));
        expect(buttonRect.height, greaterThanOrEqualTo(52));
        expect(labelRect.top, greaterThan(buttonRect.top));
        expect(labelRect.bottom, lessThan(buttonRect.bottom));
        expect(
          buttonRect.bottom,
          lessThanOrEqualTo(tester.getRect(_continue).top),
        );
        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(enabled(tester), isTrue);
        expect(providers.read(_provider).confirmedSlots, hasLength(15));
        notifier.setIntervalMinutes(60);
        await tester.pumpAndSettle();
        expect(enabled(tester), isFalse);
        expect(providers.read(_provider).confirmedSlots, isEmpty);
        expect(providers.read(_provider).maxNotifications, 4);
        expect(find.text('Confirm 5 sessions'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'suppresses Confirm button when schedule is genuinely insufficient for required learning slots',
    (tester) async {
      final date = DateTime(2028, 4, 14);
      final providers = await openFrequency(
        tester,
        clock: () => date.subtract(const Duration(days: 1)),
        start: date,
        end: date,
      );
      providers.read(_provider.notifier)
        ..selectContentType(LearningMode.summary)
        ..setActiveHours(
          startHour: 9,
          startMinute: 0,
          endHour: 11,
          endMinute: 0,
        )
        ..setIntervalMinutes(30)
        ..setMaxNotifications(10)
        ..setDocument(
          id: 'doc-large',
          title: 'Large Lecture.pdf',
          topics: [for (var i = 1; i <= 17; i++) 'Topic $i'],
        );
      final notifier = providers.read(_provider.notifier);
      notifier.state = notifier.state.copyWith(
        topicIds: {for (var i = 1; i <= 17; i++) 'Topic $i': 's-$i'},
        topicRequirements: {for (var i = 1; i <= 17; i++) 'Topic $i': 2},
      );
      await tester.pumpAndSettle();

      // 4 sessions fit, 17 summary portions needed -> no redundant Confirm button
      expect(find.text('Confirm 4 sessions'), findsNothing);
      expect(find.textContaining('needs about 17 reminders'), findsOneWidget);
      expect(find.text('Adjust schedule'), findsOneWidget);
      expect(find.text('Time window'), findsNothing);
      expect(find.text('Content settings'), findsOneWidget);
      expect(find.text('Coverage may be limited'), findsOneWidget);
      final content = find.text('Content settings');
      await tester.ensureVisible(content);
      await tester.tap(content);
      await tester.pumpAndSettle();
      expect(find.text('Configure Generated Content'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Reminder frequency'), findsOneWidget);
      expect(providers.read(_provider).intervalMinutes, 30);
      expect(providers.read(_provider).maxNotifications, 10);
      final adjust = find.text('Adjust schedule');
      await tester.ensureVisible(adjust);
      await tester.tap(adjust);
      await tester.pumpAndSettle();
      expect(find.text('Study period'), findsOneWidget);
      expect(providers.read(_provider).intervalMinutes, 30);
      expect(providers.read(_provider).maxNotifications, 10);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
