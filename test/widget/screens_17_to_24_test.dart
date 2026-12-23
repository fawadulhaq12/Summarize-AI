import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/features/settings/presentation/providers/settings_provider.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/features/concepts/data/repositories/mock_concepts_repository.dart';
import 'package:summarizeai/features/concepts/presentation/providers/concepts_provider.dart';
import 'package:summarizeai/features/documents/data/repositories/mock_documents_repository.dart';
import 'package:summarizeai/features/documents/domain/models/document_model.dart';
import 'package:summarizeai/features/documents/presentation/providers/documents_provider.dart';
import 'package:summarizeai/features/flashcards/data/repositories/mock_flashcards_repository.dart';
import 'package:summarizeai/features/flashcards/presentation/providers/flashcards_provider.dart';
import 'package:summarizeai/features/flashcards/presentation/screens/flashcards_screen.dart';
import 'package:summarizeai/features/quiz/data/repositories/mock_quiz_repository.dart';
import 'package:summarizeai/features/quiz/domain/models/question_model.dart';
import 'package:summarizeai/features/quiz/domain/models/quiz_session_model.dart';
import 'package:summarizeai/features/quiz/presentation/providers/quiz_provider.dart';
import 'package:summarizeai/features/quiz/presentation/screens/answer_explanation_screen.dart';
import 'package:summarizeai/features/quiz/presentation/screens/mcq_generator_screen.dart';
import 'package:summarizeai/features/quiz/presentation/screens/mcq_practice_screen.dart';
import 'package:summarizeai/features/quiz/presentation/screens/practice_results_screen.dart';
import 'package:summarizeai/features/study_plan/data/repositories/mock_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/revision_calendar_screen.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';
import 'package:summarizeai/features/tasks/data/repositories/mock_tasks_repository.dart';
import 'package:summarizeai/features/tasks/presentation/providers/tasks_provider.dart';
import 'package:summarizeai/features/tasks/presentation/screens/tasks_screen.dart';

class TestDocumentsRepository extends MockDocumentsRepository {
  @override
  Future<DocumentModel?> getDocumentById(String id) async {
    return DocumentModel(
      id: id,
      title: 'Machine Learning Foundations.pdf',
      type: DocumentType.pdf,
      sizeBytes: 2450000,
      createdAt: DateTime.now(),
      pageCount: 12,
      status: DocumentStatus.ready,
    );
  }
}

class TestQuizRepository extends MockQuizRepository {
  final Map<String, QuizSession> _customSessions = {};

  void seedSession(QuizSession session) {
    _customSessions[session.id] = session;
  }

  @override
  Future<QuizSession?> getQuizSession(String sessionId) async {
    if (_customSessions.containsKey(sessionId)) {
      return _customSessions[sessionId];
    }
    return super.getQuizSession(sessionId);
  }
}

QuizSession createSampleSession({
  required String id,
  bool isSubmitted = false,
  Map<int, int> userAnswers = const {},
}) {
  final questions = [
    QuestionModel(
      id: 'q-1',
      documentId: 'doc-1',
      text:
          'Which optimization algorithm iteratively adjusts parameters using the negative gradient?',
      options: [
        'Gradient Descent',
        'K-Nearest Neighbors',
        'Principal Component Analysis',
        'Random Forest',
      ],
      correctAnswerIndex: 0,
      explanation:
          'Gradient descent minimizes the objective loss function by iteratively following negative gradients.',
      conceptTitle: 'Gradient Descent Optimization',
      sourcePageReference: 'Page 5, Section 2.1',
      difficulty: QuestionDifficulty.medium,
    ),
    QuestionModel(
      id: 'q-2',
      documentId: 'doc-1',
      text: 'What is the primary function of L2 regularization?',
      options: [
        'To force weights exactly to zero',
        'To penalize large weights proportionally to squared magnitude',
        'To speed up training by eliminating bias',
        'To replace non-linear activation functions',
      ],
      correctAnswerIndex: 1,
      explanation:
          'L2 regularization adds the sum of squared weights to the loss function.',
      conceptTitle: 'Overfitting & Regularization',
      sourcePageReference: 'Page 7, Section 3.4',
      difficulty: QuestionDifficulty.hard,
    ),
  ];

  return QuizSession(
    id: id,
    documentId: 'doc-1',
    documentTitle: 'Machine Learning Foundations.pdf',
    questions: questions,
    currentIndex: 0,
    userAnswers: userAnswers,
    timeSpentSeconds: 120,
    isSubmitted: isSubmitted,
    startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
    completedAt: isSubmitted ? DateTime.now() : null,
  );
}

late StorageService _taskFixtureStorage;

Widget wrapWithProviders(
  Widget child, {
  TestDocumentsRepository? docsRepo,
  TestQuizRepository? quizRepo,
  MockFlashcardsRepository? flashcardsRepo,
  MockStudyPlanRepository? studyPlanRepo,
  MockTasksRepository? tasksRepo,
}) {
  final dRepo = docsRepo ?? TestDocumentsRepository();
  final qRepo = quizRepo ?? TestQuizRepository();
  final fRepo = flashcardsRepo ?? MockFlashcardsRepository();
  final sRepo = studyPlanRepo ?? MockStudyPlanRepository();
  final tRepo = tasksRepo ?? MockTasksRepository();

  return ProviderScope(
    overrides: [
      documentsRepositoryProvider.overrideWithValue(dRepo),
      quizRepositoryProvider.overrideWithValue(qRepo),
      flashcardsRepositoryProvider.overrideWithValue(fRepo),
      studyPlanRepositoryProvider.overrideWithValue(sRepo),
      tasksRepositoryProvider.overrideWithValue(tRepo),
      tasksOwnerProvider.overrideWithValue('task-fixture-owner'),
      notificationPreferenceProvider.overrideWith(
        (_) => NotificationPreferenceNotifier(_taskFixtureStorage),
      ),
      conceptsRepositoryProvider.overrideWithValue(MockConceptsRepository()),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _taskFixtureStorage = StorageService(await SharedPreferences.getInstance());
  });

  group('Screens 17-24 Widget Tests', () {
    testWidgets(
      'Screen 17: MCQ Generator renders document info, count chips, difficulty, and generate button',
      (tester) async {
        await tester.pumpWidget(
          wrapWithProviders(const McqGeneratorScreen(documentId: 'doc-1')),
        );
        await tester.pumpAndSettle();

        expect(find.text('MCQ Generator'), findsOneWidget);
        expect(find.text('Machine Learning Foundations.pdf'), findsOneWidget);
        expect(find.text('5 Questions'), findsOneWidget);
        expect(find.text('10 Questions'), findsOneWidget);
        expect(find.text('20 Questions'), findsOneWidget);
        expect(find.text('50 Questions'), findsOneWidget);
        expect(find.text('Easy'), findsOneWidget);
        expect(find.text('Medium'), findsOneWidget);
        expect(find.text('Hard'), findsOneWidget);
        expect(find.text('Mixed'), findsOneWidget);
        expect(find.text('Generate Practice Session'), findsOneWidget);
      },
    );

    testWidgets(
      'Screen 18: MCQ Practice renders progress, question, answer choices, and action buttons',
      (tester) async {
        final quizRepo = TestQuizRepository();
        quizRepo.seedSession(createSampleSession(id: 'quiz-active'));

        await tester.pumpWidget(
          wrapWithProviders(
            const McqPracticeScreen(sessionId: 'quiz-active'),
            quizRepo: quizRepo,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Question 1 of 2'), findsOneWidget);
        expect(
          find.textContaining('Which optimization algorithm'),
          findsOneWidget,
        );
        expect(find.text('Gradient Descent'), findsOneWidget);
        expect(find.text('K-Nearest Neighbors'), findsOneWidget);
        expect(find.text('Next'), findsOneWidget);
        expect(find.text('Skip'), findsOneWidget);
      },
    );

    testWidgets(
      'Screen 19: Answer Explanation renders submitted/correct badges, source and concept info',
      (tester) async {
        final quizRepo = TestQuizRepository();
        quizRepo.seedSession(
          createSampleSession(
            id: 'quiz-reviewed',
            userAnswers: {0: 0}, // Correctly answered question 0
          ),
        );

        await tester.pumpWidget(
          wrapWithProviders(
            const AnswerExplanationScreen(
              sessionId: 'quiz-reviewed',
              questionIndex: 0,
            ),
            quizRepo: quizRepo,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Explanation • Q1'), findsOneWidget);
        expect(find.text('Correct Answer!'), findsOneWidget);
        expect(find.text('Gradient Descent Optimization'), findsOneWidget);
        expect(find.textContaining('Page 5, Section 2.1'), findsOneWidget);
        expect(find.text('Next Question'), findsOneWidget);
      },
    );

    testWidgets(
      'Screen 20: Flashcards renders card counter, 3D flip card, bookmark and rating controls',
      (tester) async {
        await tester.pumpWidget(
          wrapWithProviders(const FlashcardsScreen(documentId: 'doc-1')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Card 1 of 5'), findsOneWidget);
        expect(find.text('What is Supervised Learning?'), findsOneWidget);
        expect(find.text('Again'), findsOneWidget);
        expect(find.text('Hard'), findsOneWidget);
        expect(find.text('Good'), findsOneWidget);
        expect(find.text('Easy'), findsOneWidget);

        // Tap card to flip
        await tester.tap(find.text('What is Supervised Learning?'));
        await tester.pumpAndSettle();

        // Back of card is now visible
        expect(find.textContaining('A foundational paradigm'), findsOneWidget);
      },
    );

    testWidgets(
      'Screen 21: Practice Results calculates and renders accuracy, metrics, and retry button',
      (tester) async {
        final quizRepo = TestQuizRepository();
        quizRepo.seedSession(
          createSampleSession(
            id: 'quiz-finished',
            isSubmitted: true,
            userAnswers: {0: 0, 1: 1}, // Both correct -> 100% accuracy
          ),
        );

        await tester.pumpWidget(
          wrapWithProviders(
            const PracticeResultsScreen(sessionId: 'quiz-finished'),
            quizRepo: quizRepo,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Practice Results'), findsOneWidget);
        expect(find.textContaining('100.0%'), findsOneWidget);
        expect(find.textContaining('Accuracy'), findsOneWidget);
        expect(find.text('Total Questions'), findsOneWidget);
        expect(find.text('Correct Answers'), findsOneWidget);
        expect(find.text('Retry Quiz'), findsOneWidget);
      },
    );

    testWidgets(
      'Screen 22: Study Plan Setup renders wizard steps and Add Study Material',
      (tester) async {
        await tester.pumpWidget(
          wrapWithProviders(const StudyPlanSetupScreen(documentId: 'doc-1')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Create Study Plan'), findsOneWidget);
        expect(find.text('Step 1 of 7'), findsOneWidget);
        expect(find.text('Add study material'), findsOneWidget);
      },
    );

    testWidgets(
      'Screen 23: Revision Calendar renders view switcher and scheduled sessions',
      (tester) async {
        await tester.pumpWidget(
          wrapWithProviders(const RevisionCalendarScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Study Planner'), findsOneWidget);
        expect(find.text('Create Study Plan'), findsOneWidget);
      },
    );

    testWidgets(
      'Screen 24: Tasks Screen renders daily progress, filters and Add Task action',
      (tester) async {
        await tester.pumpWidget(wrapWithProviders(const TasksScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Daily Tasks'), findsOneWidget);
        expect(find.text('Daily progress'), findsOneWidget);
        expect(find.text('1 of 3 completed'), findsOneWidget);
        expect(find.text('Add Task'), findsOneWidget);
        expect(find.text('All'), findsOneWidget);
        expect(find.text('Pending'), findsNWidgets(2));
        expect(find.text('Completed'), findsNWidgets(2));
        expect(find.textContaining('Biological Neural Models'), findsOneWidget);
      },
    );
  });

  group('Responsive Layout Tests across Screens 17-24', () {
    final screenSizes = [
      const Size(360, 640), // Mobile small
      const Size(768, 1024), // Tablet
      const Size(1440, 900), // Desktop Web
    ];

    for (final size in screenSizes) {
      final label = '${size.width.toInt()}x${size.height.toInt()}';

      testWidgets('Responsive $label: MCQ Generator renders without overflow', (
        tester,
      ) async {
        tester.view.physicalSize = size * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          wrapWithProviders(const McqGeneratorScreen(documentId: 'doc-1')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('MCQ Generator'), findsOneWidget);
      });

      testWidgets('Responsive $label: Flashcards renders without overflow', (
        tester,
      ) async {
        tester.view.physicalSize = size * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          wrapWithProviders(const FlashcardsScreen(documentId: 'doc-1')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Again'), findsOneWidget);
      });

      testWidgets(
        'Responsive $label: Revision Calendar renders without overflow',
        (tester) async {
          tester.view.physicalSize = size * 2.0;
          tester.view.devicePixelRatio = 2.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          await tester.pumpWidget(
            wrapWithProviders(const RevisionCalendarScreen()),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Study Planner'), findsOneWidget);
        },
      );

      testWidgets('Responsive $label: Tasks Screen renders without overflow', (
        tester,
      ) async {
        tester.view.physicalSize = size * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapWithProviders(const TasksScreen()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Daily Tasks'), findsOneWidget);
      });
    }
  });
}
