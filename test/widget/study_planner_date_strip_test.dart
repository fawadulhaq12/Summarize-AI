import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/app/theme/app_colors.dart';
import 'package:summarizeai/core/constants/app_constants.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/features/study_plan/domain/models/review_event_model.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/revision_calendar_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late StorageService storageService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      AppConstants.keyOnboardingComplete: true,
      AppConstants.keyUserData:
          '{"id":"test-user","email":"fawad@example.com","fullName":"Fawad","profileType":"student"}',
    });
    final prefs = await SharedPreferences.getInstance();
    storageService = StorageService(prefs);
  });

  Widget buildCalendarScreen({
    List<ReviewEventModel>? mockEvents,
    DateTime? initialDate,
  }) {
    return ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storageService),
        if (mockEvents != null)
          calendarEventsProvider.overrideWith((ref) async => mockEvents),
      ],
      child: const MaterialApp(
        home: RevisionCalendarScreen(),
      ),
    );
  }

  group('Study Planner Horizontal Date Strip Tests', () {
    testWidgets(
      'Today date is automatically selected and auto-scrolled into view on screen open',
      (tester) async {
        // Set viewport to mobile standard width (360x780)
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final now = DateTime.now();
        final todayDay = now.day;

        await tester.pumpWidget(buildCalendarScreen());
        await tester.pumpAndSettle();

        // Verify the screen header rendered
        expect(find.text('Study Planner'), findsOneWidget);

        // Verify the horizontal ListView is present
        final horizontalListViewFinder = find.byWidgetPredicate(
          (widget) =>
              widget is ListView && widget.scrollDirection == Axis.horizontal,
        );
        expect(horizontalListViewFinder, findsOneWidget);

        final listView = tester.widget<ListView>(horizontalListViewFinder);
        final controller = listView.controller;
        expect(controller, isNotNull);
        expect(controller!.hasClients, isTrue);

        // If today is day 5 or later, the initial offset must be greater than 0
        // because day 1..4 have scrolled past to center today!
        if (todayDay > 4) {
          expect(controller.offset, greaterThan(0.0));
        }

        // Today's date card must be visible and rendered inside the viewport
        final todayCardFinder = find.byKey(ValueKey('date_card_$todayDay'));
        expect(todayCardFinder, findsOneWidget);

        // Verify today's card container is highlighted in green (AppColors.primary)
        final containerFinder = find.descendant(
          of: todayCardFinder,
          matching: find.byType(Container),
        );
        expect(containerFinder, findsWidgets);

        final todayContainer = tester.widget<Container>(containerFinder.first);
        final decoration = todayContainer.decoration as BoxDecoration?;
        expect(decoration?.color, equals(AppColors.primary));
      },
    );

    testWidgets(
      'Tapping another date updates selection and keeps it visible',
      (tester) async {
        tester.view.physicalSize = const Size(412, 850);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final now = DateTime.now();
        final todayDay = now.day;
        final adjacentDay = todayDay > 1 ? todayDay - 1 : todayDay + 1;

        await tester.pumpWidget(buildCalendarScreen());
        await tester.pumpAndSettle();

        final horizontalListViewFinder = find.byWidgetPredicate(
          (widget) =>
              widget is ListView && widget.scrollDirection == Axis.horizontal,
        );
        final listView = tester.widget<ListView>(horizontalListViewFinder);
        final controller = listView.controller!;

        // Adjacent day is already visible in viewport since today is centered
        final adjacentDayFinder = find.byKey(ValueKey('date_card_$adjacentDay'));
        expect(adjacentDayFinder, findsOneWidget);

        // Tap adjacent day
        await tester.tap(adjacentDayFinder);
        await tester.pumpAndSettle();

        // Verify adjacent day is now selected (green)
        final adjacentContainer = tester.widget<Container>(
          find
              .descendant(of: adjacentDayFinder, matching: find.byType(Container))
              .first,
        );
        final decoration = adjacentContainer.decoration as BoxDecoration?;
        expect(decoration?.color, equals(AppColors.primary));

        // Now test jumping to day 1 and tapping it
        controller.jumpTo(0.0);
        await tester.pumpAndSettle();

        final day1Finder = find.byKey(const ValueKey('date_card_1'));
        expect(day1Finder, findsOneWidget);

        await tester.tap(day1Finder);
        await tester.pumpAndSettle();

        final day1Container = tester.widget<Container>(
          find
              .descendant(of: day1Finder, matching: find.byType(Container))
              .first,
        );
        final day1Decoration = day1Container.decoration as BoxDecoration?;
        expect(day1Decoration?.color, equals(AppColors.primary));
        expect(controller.offset, equals(0.0));
      },
    );

    testWidgets(
      'Renders cleanly without overflow at 360px and 412px widths',
      (tester) async {
        for (final width in [360.0, 412.0]) {
          tester.view.physicalSize = Size(width, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          await tester.pumpWidget(buildCalendarScreen());
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
