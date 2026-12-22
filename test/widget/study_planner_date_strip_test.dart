import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/app/theme/app_colors.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/app/router/route_names.dart';
import 'package:summarizeai/core/constants/app_constants.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/core/storage/secure_storage_service.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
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
        secureStorageServiceProvider.overrideWithValue(
          SecureStorageService(useFallback: true),
        ),
        calendarEventsProvider.overrideWith((ref) async => mockEvents ?? []),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const RevisionCalendarScreen(),
      ),
    );
  }

  group('Study Planner Horizontal Date Strip Tests', () {
    testWidgets(
      'storage error is friendly and retry opens the real empty state',
      (tester) async {
        final dio = Dio();
        var requests = 0;
        dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) {
              expect(request.path, '/study-plans/events');
              requests++;
              if (requests <= 2) {
                handler.reject(
                  DioException(
                    requestOptions: request,
                    type: DioExceptionType.badResponse,
                    response: Response(
                      requestOptions: request,
                      statusCode: 503,
                      data: {
                        'detail':
                            'Study-plan storage is unavailable. Please try again.',
                      },
                    ),
                  ),
                  true,
                );
                return;
              }
              handler.resolve(
                Response(requestOptions: request, statusCode: 200, data: []),
              );
            },
          ),
        );
        final repository = ApiStudyPlanRepository(DioClient(dio: dio));
        final router = GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => const RevisionCalendarScreen(),
            ),
            GoRoute(
              path: '/create',
              name: RouteNames.studyPlanSetup,
              builder: (_, _) =>
                  const Scaffold(body: Text('Create wizard opened')),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              calendarEventsProvider.overrideWith(
                (_) => repository.getReviewEvents(),
              ),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Study Planner unavailable'), findsOneWidget);
        expect(find.textContaining('Exception:'), findsNothing);
        expect(find.text('No study plans yet.'), findsNothing);
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(requests, 3);
        expect(find.text('No study plans yet.'), findsOneWidget);
        await tester.tap(find.text('Create Study Plan'));
        await tester.pumpAndSettle();
        expect(find.text('Create wizard opened'), findsOneWidget);
      },
    );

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

    testWidgets('Tapping another date updates selection and keeps it visible', (
      tester,
    ) async {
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
        find.descendant(of: day1Finder, matching: find.byType(Container)).first,
      );
      final day1Decoration = day1Container.decoration as BoxDecoration?;
      expect(day1Decoration?.color, equals(AppColors.primary));
      expect(controller.offset, equals(0.0));
    });

    testWidgets('Renders cleanly without overflow at 360px and 412px widths', (
      tester,
    ) async {
      for (final width in [360.0, 412.0]) {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(buildCalendarScreen());
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      }
    });
  });
}
