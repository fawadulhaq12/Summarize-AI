import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:summarizeai/app/router/route_names.dart';
import 'package:summarizeai/app/router/route_paths.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/services/summary_export_service.dart';
import 'package:summarizeai/features/summarizer/data/repositories/mock_summarizer_repository.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_model.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_source.dart';
import 'package:summarizeai/features/summarizer/domain/utils/summary_export_formatter.dart';
import 'package:summarizeai/features/summarizer/presentation/providers/summary_provider.dart';
import 'package:summarizeai/features/summarizer/presentation/screens/generated_summary_screen.dart';

class _FakeExportService extends SummaryExportService {
  SummaryExportResult nextResult = const SummaryExportResult(
    isSuccess: true,
    fileName: 'Test_summary.md',
  );
  String? lastContent;
  String? lastFileName;
  int callCount = 0;

  @override
  Future<SummaryExportResult> exportMarkdown({
    required String content,
    required String fileName,
  }) async {
    callCount++;
    lastContent = content;
    lastFileName = fileName;
    return nextResult;
  }
}

class _FailingSaveMockRepository extends MockSummarizerRepository {
  @override
  Future<bool> toggleSaveSummary(String summaryId) async {
    throw Exception('Database connection unavailable.');
  }
}

class _RecordingMockRepository extends MockSummarizerRepository {
  SummaryLength? lastLength;
  StudyDifficulty? lastDifficulty;
  List<String>? lastFocusOptions;
  int generateCount = 0;

  @override
  Future<SummaryModel> generateSummary({
    required String documentId,
    required String documentTitle,
    required SummaryType type,
    required SummaryLength length,
    SummarySourceType sourceType = SummarySourceType.document,
    String? rawText,
    StudyDifficulty difficulty = StudyDifficulty.intermediate,
    SummaryScope scope = SummaryScope.wholeDocument,
    List<int>? fileBytes,
    String? fileName,
    String? webUrl,
    List<String>? focusOptions,
    String? focus,
  }) async {
    generateCount++;
    lastLength = length;
    lastDifficulty = difficulty;
    lastFocusOptions = focusOptions;
    return super.generateSummary(
      documentId: documentId,
      documentTitle: documentTitle,
      type: type,
      length: length,
      sourceType: sourceType,
      rawText: rawText,
      difficulty: difficulty,
      scope: scope,
      fileBytes: fileBytes,
      fileName: fileName,
      webUrl: webUrl,
      focusOptions: focusOptions,
      focus: focus,
    );
  }
}

SummaryModel _buildRichSummary({
  String id = 'sum-rich-1',
  String documentId = 'doc-rich-1',
  String title =
      'Distributed Consensus Protocols & Fault-Tolerant State Machine Replication in Cloud Systems.pdf',
  SummaryLength length = SummaryLength.long,
  StudyDifficulty difficulty = StudyDifficulty.advanced,
  List<String> focusAreas = const [
    'key_definitions',
    'formulas_math',
    'exam_high_yield',
    'simple_explanation',
    'step_by_step',
  ],
  bool isSaved = false,
}) {
  return SummaryModel(
    id: id,
    documentId: documentId,
    documentTitle: title,
    summaryType: SummaryType.detailedSummary,
    summaryLength: length,
    difficulty: difficulty,
    content:
        'Distributed consensus protocols enable fault-tolerant clusters to agree on a single ordered log of commands even when network partitions or crash failures occur.\n\n'
        'By separating leader election, log replication, and safety invariants, modern protocols such as Raft provide understandable guarantees for linearizable reads and durable state machine execution.',
    keyPoints: const [
      'Leader election guarantees at most one leader per term via randomized election timeouts and majority quorums.',
      'Log matching ensures that if two entries have the same index and term, all preceding entries are identical.',
      'Commitment requires replication onto a strict majority quorum before advancing the commitIndex.',
    ],
    definitions: const [
      DefinitionItem(
        term: 'Linearizability (Strong Consistency)',
        definition:
            'A correctness condition ensuring every operation appears to execute atomically at a single point between invocation and response.',
      ),
      DefinitionItem(
        term: 'Quorum Intersection Property',
        definition:
            'Any two majority subsets of size floor(N/2) + 1 must overlap by at least one server carrying committed state.',
      ),
    ],
    formulas: const [
      FormulaItem(
        formula:
            'Q_r + Q_w > N,  where Q_w > floor(N / 2) and Q_r >= N - Q_w + 1',
        explanation:
            'Ensures read and write quorums intersect on at least one up-to-date replica across N total nodes.',
      ),
    ],
    examPoints: const [
      'Explain why Raft restricts candidates from winning election unless their log is at least as up-to-date as any majority voter.',
      'Contrast leader lease reads with ReadIndex heartbeat confirmation under clock skew.',
    ],
    simpleExplanation:
        'Imagine a team writing shared meeting notes where only one appointed captain writes entries per round, and a rule only becomes official once more than half the room writes it down.',
    stepByStep: const [
      'Followers monitor leader heartbeats until a randomized election timeout expires.',
      'A follower increments its current term, transitions to candidate, and broadcasts RequestVote RPCs.',
      'Upon securing votes from a strict majority, the new leader sends AppendEntries heartbeats to establish authority.',
      'Client commands append to the leader log, replicate to followers, and apply to the state machine once majority-committed.',
    ],
    focusAreas: focusAreas,
    sourceReferences: const [
      'Section 5.2: Leader Election & Randomized Timeouts',
      'Section 5.4: Safety & Log Completeness Restrictions',
    ],
    createdAt: DateTime(2026, 12, 1, 10, 30),
    isSaved: isSaved,
    sourceType: SummarySourceType.document,
    wordCount: 240,
  );
}

void main() {
  group('SummaryExportFormatter Unit Tests', () {
    test(
      'toPlainText and toMarkdown include ONLY active selected sections',
      () {
        final full = _buildRichSummary(
          focusAreas: const ['key_definitions', 'exam_high_yield'],
        );

        final plain = SummaryExportFormatter.toPlainText(full);
        final md = SummaryExportFormatter.toMarkdown(full);

        // Included active sections
        expect(plain, contains('OVERVIEW'));
        expect(plain, contains('CORE TAKEAWAYS & FINDINGS'));
        expect(plain, contains('KEY DEFINITIONS & VOCABULARY'));
        expect(plain, contains('Linearizability (Strong Consistency)'));
        expect(plain, contains('EXAM HIGH-YIELD POINTS'));
        expect(plain, contains('DOCUMENT SOURCE REFERENCES'));

        expect(md, contains('# ${full.documentTitle}'));
        expect(md, contains('## Overview'));
        expect(md, contains('## Key Definitions & Vocabulary'));
        expect(md, contains('## Exam High-Yield Points'));
        expect(md, contains('## Document Source References'));

        // Unselected sections MUST NOT be exported or copied
        expect(plain, isNot(contains('FORMULAS & MATH')));
        expect(plain, isNot(contains('SIMPLE EXPLANATION')));
        expect(plain, isNot(contains('STEP-BY-STEP EXPLANATION')));
        expect(md, isNot(contains('## Formulas & Math')));
        expect(md, isNot(contains('## Simple Explanation')));
        expect(md, isNot(contains('## Step-by-Step Explanation')));
      },
    );

    test(
      'buildSanitizedFilename removes extension and unsafe chars cleanly',
      () {
        expect(
          SummaryExportFormatter.buildSanitizedFilename(
            'Lecture 9: Raft/Consensus <Cloud>?.pdf',
          ),
          'Lecture_9_Raft_Consensus_Cloud_summary.md',
        );
        expect(
          SummaryExportFormatter.buildSanitizedFilename('   '),
          'study_summary.md',
        );
      },
    );

    test('estimateReadingMinutes accounts for all active sections', () {
      final withoutFocus = _buildRichSummary(focusAreas: const []);
      final withAllFocus = _buildRichSummary();

      expect(
        SummaryExportFormatter.estimateReadingMinutes(withAllFocus),
        greaterThanOrEqualTo(
          SummaryExportFormatter.estimateReadingMinutes(withoutFocus),
        ),
      );
    });
  });

  group('GeneratedSummaryScreen Responsive & Functional Tests', () {
    testWidgets(
      'Renders formatted headings, lists, inline formulas and tables',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final summary = _buildRichSummary().copyWith(
          content: '''## Circuit concepts
- **Voltage** describes potential difference.
1. Apply `V = I × R`.

| Quantity | Symbol |
| --- | --- |
| Current | I |''',
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              summaryGenerationNotifierProvider.overrideWith(
                (ref) => SummaryGenerationNotifier(ref)..setSummary(summary),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const GeneratedSummaryScreen(documentId: 'doc-rich-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Circuit concepts'), findsOneWidget);
        expect(
          find.text('Voltage describes potential difference.'),
          findsOneWidget,
        );
        expect(find.text('Apply V = I × R.'), findsOneWidget);
        expect(find.byType(Table), findsOneWidget);
        expect(find.text('Quantity'), findsOneWidget);
      },
    );

    for (final width in [320.0, 360.0, 390.0, 430.0, 1024.0]) {
      testWidgets(
        'Renders cleanly with zero overflow at width $width (all 5 focus areas)',
        (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final rich = _buildRichSummary();

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                summaryGenerationNotifierProvider.overrideWith(
                  (ref) => SummaryGenerationNotifier(ref)..setSummary(rich),
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: const GeneratedSummaryScreen(documentId: 'doc-rich-1'),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Summary'), findsOneWidget);
          expect(find.text(rich.documentTitle), findsOneWidget);
          expect(find.text('Create study plan'), findsOneWidget);
          expect(find.text('Overview'), findsOneWidget);
          expect(find.text('Key points'), findsOneWidget);
          expect(find.text('Key definitions'), findsOneWidget);
          expect(find.text('Formulas & math'), findsOneWidget);
          expect(find.text('Exam key points'), findsOneWidget);
          expect(find.text('Simple explanation'), findsOneWidget);
          expect(find.text('Step-by-step explanation'), findsOneWidget);
          expect(find.text('Source references'), findsOneWidget);
          expect(find.text('Regenerate'), findsOneWidget);
          expect(find.text('Save Summary'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'Supports dark mode and 1.6x accessibility text scaling on 320px screen without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final rich = _buildRichSummary(isSaved: true);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              summaryGenerationNotifierProvider.overrideWith(
                (ref) => SummaryGenerationNotifier(ref)..setSummary(rich),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.6)),
                child: child!,
              ),
              home: const GeneratedSummaryScreen(documentId: 'doc-rich-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Saved'), findsOneWidget);
        expect(find.text('Regenerate'), findsOneWidget);
      },
    );

    testWidgets(
      'Bookmark and Save stay synchronized and persist across screen reopen',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mockRepo = MockSummarizerRepository();
        final summary = _buildRichSummary(
          id: 'sum-persist-1',
          documentId: 'doc-persist-1',
          focusAreas: const ['key_definitions'],
          isSaved: false,
        );
        await tester.runAsync(() => mockRepo.saveSummary(summary));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              summarizerRepositoryProvider.overrideWithValue(mockRepo),
              summaryGenerationNotifierProvider.overrideWith(
                (ref) => SummaryGenerationNotifier(ref)..setSummary(summary),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const GeneratedSummaryScreen(documentId: 'doc-persist-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byTooltip('Save Summary'), findsOneWidget);
        expect(find.text('Save Summary'), findsOneWidget);

        // Tap header Bookmark icon
        await tester.ensureVisible(find.text('Save Summary'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Summary'));
        await tester.pumpAndSettle();

        // Both header bookmark and bottom button synchronize to Saved state
        expect(find.byTooltip('Remove from Saved'), findsOneWidget);
        expect(find.text('Saved'), findsOneWidget);
        expect(
          find.text('Summary saved to library collection.'),
          findsOneWidget,
        );

        // Reopen screen cleanly using a fresh ProviderScope backed by the same repo (simulates reopen)
        debugPrint('TEST2: mounting reopened ProviderScope');
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              summarizerRepositoryProvider.overrideWithValue(mockRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const GeneratedSummaryScreen(documentId: 'doc-persist-1'),
            ),
          ),
        );
        debugPrint('TEST2: pumping 200ms');
        await tester.pump(const Duration(milliseconds: 200));
        debugPrint('TEST2: pumpAndSettle');
        await tester.pumpAndSettle();
        debugPrint('TEST2: settled');

        expect(find.text('Saved'), findsOneWidget);
        expect(find.byTooltip('Remove from Saved'), findsOneWidget);

        // Unbookmark via bottom button
        await tester.ensureVisible(find.text('Saved'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Saved'));
        await tester.pumpAndSettle();

        expect(find.text('Save Summary'), findsOneWidget);
        expect(find.text('Summary removed from saved.'), findsOneWidget);
      },
    );

    testWidgets('Handles save error gracefully without fake saved toggle', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final failingRepo = _FailingSaveMockRepository();
      final summary = _buildRichSummary(isSaved: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            summarizerRepositoryProvider.overrideWithValue(failingRepo),
            summaryGenerationNotifierProvider.overrideWith(
              (ref) => SummaryGenerationNotifier(ref)..setSummary(summary),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const GeneratedSummaryScreen(documentId: 'doc-rich-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Save Summary'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Summary'));
      await tester.pumpAndSettle();

      // Still unsaved and shows error message
      expect(find.text('Save Summary'), findsOneWidget);
      expect(
        find.textContaining('Database connection unavailable'),
        findsOneWidget,
      );
    });

    testWidgets(
      'Copy Summary, Copy Key Points, and Download Markdown export complete displayed content',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final List<String> clipboardWrites = [];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map;
                clipboardWrites.add(args['text']?.toString() ?? '');
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final fakeExport = _FakeExportService();
        final summary = _buildRichSummary(
          title: 'Lecture 9: Consensus.pdf',
          focusAreas: const ['key_definitions', 'step_by_step'],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              summaryExportServiceProvider.overrideWithValue(fakeExport),
              summaryGenerationNotifierProvider.overrideWith(
                (ref) => SummaryGenerationNotifier(ref)..setSummary(summary),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const GeneratedSummaryScreen(documentId: 'doc-rich-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Copy complete summary
        await tester.tap(find.byTooltip('Copy Summary'));
        await tester.pumpAndSettle();

        expect(clipboardWrites, hasLength(1));
        expect(clipboardWrites.first, contains('Lecture 9: Consensus.pdf'));
        expect(clipboardWrites.first, contains('OVERVIEW'));
        expect(clipboardWrites.first, contains('CORE TAKEAWAYS & FINDINGS'));
        expect(clipboardWrites.first, contains('KEY DEFINITIONS & VOCABULARY'));
        expect(clipboardWrites.first, contains('STEP-BY-STEP EXPLANATION'));
        expect(clipboardWrites.first, isNot(contains('FORMULAS & MATH')));
        expect(find.text('Summary copied to clipboard.'), findsOneWidget);

        // 2. Copy Key Points (dismiss snackbar or scroll into center view so floating snackbar does not cover it)
        await tester.ensureVisible(find.text('Copy Key Points'));
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy Key Points'));
        await tester.pumpAndSettle();
        expect(clipboardWrites, hasLength(2));
        expect(clipboardWrites[1], contains('1. Leader election guarantees'));
        expect(find.text('Key takeaways copied to clipboard.'), findsOneWidget);

        // 3. Real Download Markdown
        await tester.tap(find.byTooltip('Download Markdown'));
        await tester.pumpAndSettle();
        expect(fakeExport.callCount, 1);
        expect(fakeExport.lastFileName, 'Lecture_9_Consensus_summary.md');
        expect(fakeExport.lastContent, contains('# Lecture 9: Consensus.pdf'));
        expect(
          fakeExport.lastContent,
          contains('## Key Definitions & Vocabulary'),
        );
        expect(fakeExport.lastContent, contains('## Step-by-Step Explanation'));
        expect(fakeExport.lastContent, isNot(contains('## Formulas & Math')));
        expect(find.textContaining('Exported '), findsOneWidget);

        // 4. Download cancellation does NOT show fake success snackbar
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        fakeExport.nextResult = const SummaryExportResult(isCancelled: true);
        await tester.tap(find.byTooltip('Download Markdown'));
        await tester.pumpAndSettle();
        expect(fakeExport.callCount, 2);
        expect(find.textContaining('Exported '), findsNothing);
      },
    );

    testWidgets(
      'Regenerate preserves length, difficulty, and focusAreas; Suggested Next Actions navigate cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final recordingRepo = _RecordingMockRepository();
        final summary = _buildRichSummary(
          length: SummaryLength.short,
          difficulty: StudyDifficulty.beginner,
          focusAreas: const ['key_definitions', 'exam_high_yield'],
        );

        String? lastNavigatedRoute;
        Object? lastExtra;

        final router = GoRouter(
          initialLocation: '/generated/doc-rich-1',
          routes: [
            GoRoute(
              path: '/generated/:id',
              builder: (context, state) => GeneratedSummaryScreen(
                documentId: state.pathParameters['id']!,
              ),
            ),
            GoRoute(
              path: RoutePaths.studyPlanSetup,
              name: RouteNames.studyPlanSetup,
              builder: (context, state) {
                lastNavigatedRoute = RouteNames.studyPlanSetup;
                lastExtra = state.extra;
                return const Scaffold(body: Text('Study Plan Target'));
              },
            ),
            GoRoute(
              path: RoutePaths.actionItems,
              name: RouteNames.actionItems,
              builder: (context, state) {
                lastNavigatedRoute = RouteNames.actionItems;
                lastExtra = state.extra;
                return const Scaffold(body: Text('Tasks Target'));
              },
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              summarizerRepositoryProvider.overrideWithValue(recordingRepo),
              summaryGenerationNotifierProvider.overrideWith(
                (ref) => SummaryGenerationNotifier(ref)..setSummary(summary),
              ),
            ],
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Regenerate preserves original settings
        final regenBtn = find.text('Regenerate');
        await tester.ensureVisible(regenBtn);
        await tester.tap(regenBtn);
        await tester.pumpAndSettle();

        expect(recordingRepo.generateCount, 1);
        expect(recordingRepo.lastLength, SummaryLength.short);
        expect(recordingRepo.lastDifficulty, StudyDifficulty.beginner);
        expect(recordingRepo.lastFocusOptions, const [
          'key_definitions',
          'exam_high_yield',
        ]);

        // 2. Suggested Action 1: Schedule Notifications -> Study Planner
        final scheduleCard = find.text('Create study plan');
        await tester.ensureVisible(scheduleCard);
        await tester.tap(scheduleCard);
        await tester.pumpAndSettle();

        expect(lastNavigatedRoute, RouteNames.studyPlanSetup);
        expect((lastExtra as Map)['title'], summary.documentTitle);

        // Pop back and test Action 2: Convert to Tasks -> Task Manager
        router.pop();
        await tester.pumpAndSettle();

        final tasksCard = find.text('Convert to Tasks');
        await tester.ensureVisible(tasksCard);
        await tester.tap(tasksCard);
        await tester.pumpAndSettle();

        expect(lastNavigatedRoute, RouteNames.actionItems);
        expect((lastExtra as Map)['title'], summary.documentTitle);
      },
    );
  });
}
