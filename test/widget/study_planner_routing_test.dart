import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/app/app.dart';
import 'package:summarizeai/core/constants/app_constants.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/revision_calendar_screen.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late StorageService storageService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      AppConstants.keyOnboardingComplete: true,
      AppConstants.keyUserData:
          '{"id":"test-user","email":"user@example.com","fullName":"Test User","profileType":"student"}',
    });
    final prefs = await SharedPreferences.getInstance();
    storageService = StorageService(prefs);
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [storageServiceProvider.overrideWithValue(storageService)],
      child: const RecallAiApp(),
    );
  }

  testWidgets(
    'Dashboard Study Planner quick action opens Study Planner overview',
    (tester) async {
      tester.view.physicalSize = const Size(400, 850);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // Find the Study Planner quick action card on Home
      final studyPlannerCard = find.text('Study Planner');
      expect(studyPlannerCard, findsWidgets);

      // Tap the Study Planner feature card
      await tester.tap(studyPlannerCard.first);
      await tester.pumpAndSettle();

      // Verify it opens Study Planner Overview (RevisionCalendarScreen)
      expect(find.byType(RevisionCalendarScreen), findsOneWidget);
      expect(find.text('Create Study Plan'), findsOneWidget);

      // Verify tapping Create Study Plan opens Step 1 of the wizard
      await tester.tap(find.text('Create Study Plan'));
      await tester.pumpAndSettle();
      expect(find.byType(StudyPlanSetupScreen), findsOneWidget);
      expect(find.text('Add Study Material'), findsOneWidget);
      expect(find.text('Step 1 of 7'), findsOneWidget);
    },
  );

  testWidgets(
    'Bottom Navigation Planner tab opens RevisionCalendarScreen overview',
    (tester) async {
      tester.view.physicalSize = const Size(400, 850);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // Find the Planner tab on the bottom navigation bar
      final plannerNavDestination = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Planner'),
      );
      expect(plannerNavDestination, findsOneWidget);

      // Tap Planner tab
      await tester.tap(plannerNavDestination);
      await tester.pumpAndSettle();

      // Verify it opens the RevisionCalendarScreen (the overview screen with calendar)
      expect(find.byType(RevisionCalendarScreen), findsOneWidget);
      expect(find.text('Create Study Plan'), findsOneWidget);

      // Tap Create Study Plan from the overview
      await tester.tap(find.text('Create Study Plan'));
      await tester.pumpAndSettle();

      // Verify it opens Step 1 of the wizard
      expect(find.byType(StudyPlanSetupScreen), findsOneWidget);
      expect(find.text('Add Study Material'), findsOneWidget);
    },
  );
}
