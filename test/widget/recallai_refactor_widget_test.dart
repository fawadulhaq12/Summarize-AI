import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/core/storage/secure_storage_service.dart';
import 'package:summarizeai/features/curriculum/presentation/screens/chapter_explorer_screen.dart';
import 'package:summarizeai/features/curriculum/presentation/screens/subject_library_screen.dart';
import 'package:summarizeai/features/curriculum/presentation/screens/topic_explorer_screen.dart';
import 'package:summarizeai/features/curriculum/presentation/providers/curriculum_provider.dart';
import 'package:summarizeai/features/curriculum/data/repositories/mock_curriculum_repository.dart';
import 'package:summarizeai/features/smart_recall/presentation/screens/smart_recall_setup_screen.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/daily_study_goals_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

void main() {
  late StorageService storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    storage = StorageService(prefs);
  });

  Widget wrapWidget(Widget widget) {
    return ProviderScope(
      overrides: [storageServiceProvider.overrideWithValue(storage), secureStorageServiceProvider.overrideWithValue(SecureStorageService(useFallback: true)), curriculumRepositoryProvider.overrideWithValue(MockCurriculumRepository())],
      child: MaterialApp(theme: AppTheme.lightTheme, home: widget),
    );
  }

  group('Part 16 Mandatory Widget Tests: RecallAI Refactor Screens', () {
    // 1. Subject Library Screen
    testWidgets(
      '1. SubjectLibraryScreen renders header, search bar, subject cards, and FAB',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapWidget(const SubjectLibraryScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Subject Library'), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
        expect(find.text('Pharmacology & Therapeutics'), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsOneWidget);
      },
    );

    // 2. Chapter Explorer Screen
    testWidgets(
      '2. ChapterExplorerScreen renders chapters with page range and progress',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          wrapWidget(const ChapterExplorerScreen(documentId: 'doc-1')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Chapter Explorer'), findsOneWidget);
        expect(find.textContaining('Clinical Imaging'), findsWidgets);
        expect(find.text('Explore Topics'), findsWidgets);
      },
    );

    // 3. Topic Explorer Screen
    testWidgets(
      '3. TopicExplorerScreen renders topics, summaries, and action buttons',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          wrapWidget(const TopicExplorerScreen(chapterId: 'chap-201')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Read Summary'), findsWidgets);
        expect(find.text('Practice MCQs'), findsWidgets);
        expect(find.text('Flashcards'), findsWidgets);
      },
    );

    // 4. Smart Recall Setup Screen
    testWidgets(
      '4. SmartRecallSetupScreen renders modes, slider, and save button',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapWidget(const SmartRecallSetupScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Smart Recall Setup'), findsOneWidget);
        expect(find.text('Key Concepts'), findsOneWidget);
        expect(find.text('MCQs'), findsOneWidget);
        expect(find.text('Flashcards'), findsOneWidget);
        expect(find.text('Save Configuration'), findsOneWidget);
      },
    );

    // 5. Daily Study Goals Screen
    testWidgets(
      '5. DailyStudyGoalsScreen renders progress bar, categories, and goals',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapWidget(const DailyStudyGoalsScreen()));
        await tester.pumpAndSettle();

        expect(find.text("Daily Study Target"), findsOneWidget);
        expect(find.textContaining('All Goals'), findsOneWidget);
        expect(find.textContaining('Pending'), findsOneWidget);
        expect(find.textContaining('Completed'), findsOneWidget);
      },
    );
  });
}
