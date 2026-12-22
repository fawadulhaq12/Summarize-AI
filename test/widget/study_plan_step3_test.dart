import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/app/theme/app_colors.dart';
import 'package:summarizeai/features/documents/data/repositories/mock_documents_repository.dart';
import 'package:summarizeai/features/documents/presentation/providers/documents_provider.dart';
import 'package:summarizeai/features/study_plan/data/repositories/mock_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';

class DraftStudyPlanRepository extends MockStudyPlanRepository {
  @override
  Future<StudyPlanModel?> getStudyPlanForDocument(String documentId) async =>
      StudyPlanModel(
        id: 'draft',
        documentId: documentId,
        documentTitle: 'Machine Learning Foundations.pdf',
        wordCount: 740,
        contentType: LearningMode.quiz,
        maxNotifications: 3,
      );
}

Widget wrapWithProviders(Widget child) {
  return ProviderScope(
    overrides: [
      documentsRepositoryProvider.overrideWithValue(MockDocumentsRepository()),
      studyPlanRepositoryProvider.overrideWithValue(DraftStudyPlanRepository()),
      studyRecommendationProvider.overrideWith((ref, key) async {
        throw StateError('Recommendation is unavailable in this fixture.');
      }),
      studyClockProvider.overrideWithValue(() => DateTime(2032, 7, 2, 6)),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a new draft requires a content type before continuing', (tester) async {
    await tester.pumpWidget(wrapWithProviders(const StudyPlanSetupScreen(initialStep: 1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 7'), findsOneWidget);
    await tester.tap(find.text('Quiz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Step 3 of 7'), findsOneWidget);
  });

  testWidgets('switches single format, retains it on Back and resets incompatible settings', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrapWithProviders(const StudyPlanSetupScreen(documentId: 'doc-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(StudyPlanSetupScreen)));
    final provider = studyPlanSetupNotifierProvider('doc-1');
    final notifier = container.read(provider.notifier);
    notifier.setQuizDifficulty('Hard');
    notifier.setMaxNotifications(2);

    void expectOnlySelected(LearningMode selected) {
      expect(container.read(provider).contentType, selected);
      for (final mode in LearningMode.values) {
        final card = tester.widget<Semantics>(
          find.byKey(ValueKey('study-format-${mode.name}')),
        );
        final decoration = (card.child! as Container).decoration! as BoxDecoration;
        final border = decoration.border! as Border;
        final expected = mode == selected;
        expect(card.properties.selected, expected, reason: mode.label);
        expect(decoration.color, expected ? AppColors.primaryLight : AppColors.surface);
        expect(border.top.color, expected ? AppColors.primary : AppColors.border);
        expect(border.top.width, expected ? 2 : 1);
      }
    }

    for (final mode in LearningMode.values) {
      await tester.tap(find.text(mode.label));
      await tester.pumpAndSettle();
      expectOnlySelected(mode);
    }
    await tester.tap(find.text('Key Points'));
    await tester.pumpAndSettle();
    expectOnlySelected(LearningMode.keyPoints);
    expect(container.read(provider).quizDifficulty, 'Medium');
    expect(container.read(provider).maxNotifications, 2);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expectOnlySelected(LearningMode.keyPoints);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('1 Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Key Point Settings'), findsOneWidget);
    expect(find.text('Quiz Settings'), findsNothing);
    expect(find.text('Flashcard Settings'), findsNothing);
    expect(find.text('Summary Settings'), findsNothing);
  });

  Future<void> tap(WidgetTester tester, String label) async {
    final finder = find.text(label, findRichText: true);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<StudyPlanSetupNotifier> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrapWithProviders(
      const StudyPlanSetupScreen(documentId: 'doc-1', initialStep: 2),
    ));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(StudyPlanSetupScreen)));
    return container.read(studyPlanSetupNotifierProvider('doc-1').notifier);
  }

  StudyPlanModel draft(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(StudyPlanSetupScreen)),
  ).read(studyPlanSetupNotifierProvider('doc-1'));

  testWidgets('period presets use inclusive days across a year boundary', (tester) async {
    final notifier = await open(tester);
    expect(find.text('Study period'), findsOneWidget);
    expect(find.text('Recommended duration'), findsOneWidget);
    expect(find.text('Choose dates manually'), findsOneWidget);
    expect(find.byType(DatePickerDialog), findsNothing);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.text('Back'), findsNothing);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue')).onPressed, isNull);
    notifier.setDateRange(DateTime(2032, 12, 31), DateTime(2032, 12, 31));
    await tester.pumpAndSettle();
    for (final (label, days, end) in [
      ('1 Day', 1, DateTime(2032, 12, 31)),
      ('1 Week', 7, DateTime(2033, 1, 6)),
      ('2 Weeks', 14, DateTime(2033, 1, 13)),
      ('1 Month', 30, DateTime(2033, 1, 29)),
    ]) {
      await tap(tester, label);
      expect(draft(tester).totalDays, days);
      expect(draft(tester).endDate, end);
      expect(tester.widget<Semantics>(find.byKey(ValueKey('study-period-$label'))).properties.selected, isTrue);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('independent pickers enforce date bounds and clear preset for custom range', (tester) async {
    await open(tester);
    await tap(tester, 'Start date');
    final startPicker = tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
    expect(startPicker.firstDate, DateTime(2032, 7, 2));
    await tap(tester, '15');
    await tap(tester, 'OK');
    expect(find.text('15 Jul 2032'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue')).onPressed, isNull);
    await tap(tester, 'End date');
    final endPicker = tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
    expect(endPicker.firstDate, DateTime(2032, 7, 15));
    await tap(tester, '22');
    await tap(tester, 'OK');
    expect(find.textContaining('8 calendar days', findRichText: true), findsOneWidget);
    for (final preset in ['1 Day', '1 Week', '2 Weeks', '1 Month']) {
      expect(tester.widget<Semantics>(find.byKey(ValueKey('study-period-$preset'))).properties.selected, isFalse);
    }
    await tap(tester, 'Continue');
    expect(find.text('Step 4 of 7'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('22 Jul 2032'), findsOneWidget);
  });

  testWidgets('weekdays, weekends and Select all update the actual study days', (tester) async {
    final notifier = await open(tester);
    notifier.setDateRange(DateTime(2032, 7, 3), DateTime(2032, 7, 3));
    await tester.pumpAndSettle();
    expect(draft(tester).weekdays, {DateTime.saturday});
    expect(find.textContaining('1 study day', findRichText: true), findsOneWidget);
    await tap(tester, 'Sat');
    expect(draft(tester).weekdays, {DateTime.saturday});
    await tap(tester, '1 Week');
    await tap(tester, 'Sat');
    await tap(tester, 'Sun');
    expect(find.textContaining('5 study days', findRichText: true), findsOneWidget);
    expect(find.textContaining('7 calendar days', findRichText: true), findsOneWidget);
    await tap(tester, 'Select all');
    expect(draft(tester).weekdays, {1, 2, 3, 4, 5, 6, 7});
    expect(find.textContaining('7 study days', findRichText: true), findsOneWidget);
  });
}