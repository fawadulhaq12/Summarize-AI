import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:summarizeai/app/router/route_names.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/features/summarizer/data/repositories/summarizer_repository_impl.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_source.dart';
import 'package:summarizeai/features/summarizer/presentation/providers/summary_provider.dart';
import 'package:summarizeai/features/summarizer/presentation/screens/generated_summary_screen.dart';
import 'package:summarizeai/features/summarizer/presentation/screens/summary_history_screen.dart';
import 'package:summarizeai/features/summarizer/presentation/screens/summary_workspace_screen.dart';

Widget createSummaryWorkspaceTestWidget() {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: const SummaryWorkspaceScreen(),
    ),
  );
}

void main() {
  testWidgets('Displays the exact backend summary for an uploaded document', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dio = Dio();
    final repository = SummarizerRepositoryImpl(DioClient(dio: dio));
    var requests = 0;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          final form = request.data as FormData;
          expect(form.files.single.value.filename, 'lecture.pdf');
          requests++;
          if (requests == 1) {
            handler.reject(
              DioException(
                requestOptions: request,
                type: DioExceptionType.connectionError,
              ),
            );
            return;
          }
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: 200,
              data: {
                'id': 'server-summary-id',
                'document_id': 'server-document-id',
                'title': 'Lecture',
                'overview': 'Actual response from the summary endpoint.',
                'key_points': ['Lecture finding'],
                'source_type': 'document',
                'length_mode': 'medium',
                'created_at': '2026-12-01T00:00:00Z',
              },
            ),
          );
        },
      ),
    );
    final source = SummarySource(
      id: 'file-local-upload',
      type: SummarySourceType.document,
      title: 'lecture.pdf',
      fileName: 'lecture.pdf',
      fileBytes: Uint8List.fromList([37, 80, 68, 70]),
      characterCount: 4,
      wordCount: 0,
      createdAt: DateTime(2026),
    );
    String? resultId;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => SummaryWorkspaceScreen(initialSource: source),
        ),
        GoRoute(
          path: '/summary/:id',
          name: RouteNames.generatedSummary,
          builder: (_, state) {
            resultId = state.pathParameters['id'];
            return GeneratedSummaryScreen(
              documentId: resultId!,
              initialSource: state.extra as SummarySource,
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          summarizerRepositoryProvider.overrideWithValue(repository),
          recentSummariesProvider.overrideWith((_) async => []),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Generate summary'));
    await tester.pumpAndSettle();

    expect(resultId, isNull);
    expect(
      find.textContaining('Could not reach the summarization server'),
      findsOneWidget,
    );
    await tester.tap(find.text('Generate summary'));
    await tester.pumpAndSettle();

    expect(requests, 2);
    expect(resultId, 'server-summary-id');
    expect(
      find.text('Actual response from the summary endpoint.'),
      findsOneWidget,
    );
    expect(find.text('No Summary Generated'), findsNothing);
  });

  group('SummaryWorkspaceScreen UI/UX Refinement Tests', () {
    testWidgets('History navigation preserves draft and selected preferences', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const SummaryWorkspaceScreen()),
          GoRoute(
            path: '/history',
            name: RouteNames.summaryHistory,
            builder: (_, _) => const SummaryHistoryScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [recentSummariesProvider.overrideWith((_) async => [])],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'Lecture notes to preserve.',
      );
      await tester.tap(find.text('Detailed'));
      await tester.tap(find.text('Advanced'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Summary history'));
      await tester.pumpAndSettle();
      expect(find.byType(SummaryHistoryScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Lecture notes to preserve.'), findsOneWidget);
      expect(find.text('4 words'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SummaryWorkspaceScreen)),
      );
      expect(container.read(selectedSummaryLengthProvider).label, 'Detailed');
      expect(container.read(selectedStudyDifficultyProvider).label, 'Advanced');
    });

    for (final (width, dark) in [(320.0, true), (390.0, false)]) {
      testWidgets('Workspace and focus controls fit a $width px viewport', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: const SummaryWorkspaceScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.enterText(
          find.byType(TextField),
          'A source to preserve while configuring focus.',
        );
        await tester.dragFrom(Offset(width / 2, 580), const Offset(0, -480));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Focus & concepts'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Focus & concepts'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Key definitions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apply · 1 selected'));
        await tester.pumpAndSettle();
        expect(find.text('1 selected'), findsOneWidget);
        expect(
          find.text('A source to preserve while configuring focus.'),
          findsOneWidget,
        );
      });
    }

    testWidgets('Renders all primary sections in the new information flow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(createSummaryWorkspaceTestWidget());
      await tester.pumpAndSettle();

      // 1. Top Section
      expect(find.text('Text Summarizer'), findsOneWidget);
      expect(find.byTooltip('Summary history'), findsOneWidget);

      // 2. Main Input Card
      expect(find.text('Add your content'), findsOneWidget);
      expect(find.text('Paste from clipboard'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Paste or type your text here...'), findsOneWidget);

      // 3. Upload Document Section (Below Main Input Card)
      expect(find.text('Upload document'), findsOneWidget);
      expect(find.textContaining('PDF, PPTX, DOCX, TXT'), findsOneWidget);

      // 4. Summary Length Section
      expect(find.text('Summary length'), findsOneWidget);
      expect(find.text('Short'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Detailed'), findsOneWidget);

      // 4B. Difficulty Level Section
      expect(find.text('Difficulty level'), findsOneWidget);
      expect(find.text('Beginner'), findsOneWidget);
      expect(find.text('Intermediate'), findsOneWidget);
      expect(find.text('Advanced'), findsOneWidget);

      expect(find.text('Focus & concepts'), findsOneWidget);
      expect(find.text('Optional'), findsOneWidget);
      expect(find.text('Generate summary'), findsOneWidget);
    });

    testWidgets(
      'Enforces layout ordering: Upload Document is below Main Input Card',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(createSummaryWorkspaceTestWidget());
        await tester.pumpAndSettle();

        final inputCardFinder = find.text('Add your content');
        final uploadDocFinder = find.text('Upload document');
        final generateBtnFinder = find.text('Generate summary');

        final inputCardY = tester.getTopLeft(inputCardFinder).dy;
        final uploadDocY = tester.getTopLeft(uploadDocFinder).dy;
        final generateBtnY = tester.getTopLeft(generateBtnFinder).dy;

        // Assert that Upload Document appears strictly below Main Input Card
        expect(uploadDocY, greaterThan(inputCardY));
        // Assert that Generate Summary button appears below Upload Document
        expect(generateBtnY, greaterThan(uploadDocY));
      },
    );

    testWidgets('Shows validation error on empty submit and clears on input', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(createSummaryWorkspaceTestWidget());
      await tester.pumpAndSettle();

      // Tap Generate Summary with empty text
      final generateBtn = find.text('Generate summary');
      await tester.tap(generateBtn);
      await tester.pumpAndSettle();

      expect(find.text('Add text or upload a document first.'), findsOneWidget);

      // Enter short text (<20 characters)
      await tester.enterText(find.byType(TextField), 'Short note');
      await tester.pumpAndSettle();

      // Submit short text
      await tester.tap(generateBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('at least 30 words'), findsOneWidget);
    });

    testWidgets(
      'Toggles Summary Length and Focus options smoothly and verifies unselected default',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        late WidgetRef capturedRef;
        await tester.pumpWidget(
          ProviderScope(
            child: Consumer(
              builder: (context, ref, _) {
                capturedRef = ref;
                return MaterialApp(
                  theme: AppTheme.lightTheme,
                  home: const SummaryWorkspaceScreen(),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify all 5 options are false by default
        expect(capturedRef.read(extractKeyConceptsProvider), isFalse);
        expect(capturedRef.read(extractFormulasProvider), isFalse);
        expect(capturedRef.read(extractExamPointsProvider), isFalse);
        expect(capturedRef.read(extractSimpleExplanationProvider), isFalse);
        expect(capturedRef.read(extractStepByStepExplanationProvider), isFalse);

        // Tap Detailed
        await tester.tap(find.text('Detailed'));
        await tester.pumpAndSettle();

        // Tap Key Definitions
        await tester.tap(find.text('Focus & concepts'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Key definitions'));
        await tester.tap(find.text('Formulas & math'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apply · 2 selected'));
        await tester.pumpAndSettle();

        // Verify Key Definitions is now true
        expect(capturedRef.read(extractKeyConceptsProvider), isTrue);
        expect(capturedRef.read(extractFormulasProvider), isTrue);
        expect(capturedRef.read(extractExamPointsProvider), isFalse);

        // Verify no crashes or errors
        expect(find.text('Detailed'), findsOneWidget);
        expect(find.text('2 selected'), findsOneWidget);
        await tester.tap(find.text('Focus & concepts'));
        await tester.pumpAndSettle();
        expect(find.text('Apply · 2 selected'), findsOneWidget);
        await tester.tap(find.text('Clear selection'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apply · 0 selected'));
        await tester.pumpAndSettle();
        expect(find.text('Optional'), findsOneWidget);
      },
    );

    testWidgets('Updates character and word counter and allows clearing text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(createSummaryWorkspaceTestWidget());
      await tester.pumpAndSettle();

      const sampleNotes =
          'Cellular respiration is the metabolic process converting biochemical energy to ATP.';
      await tester.enterText(find.byType(TextField), sampleNotes);
      await tester.pumpAndSettle();

      // 11 words
      expect(find.text('11 words'), findsOneWidget);
      expect(find.byTooltip('Clear'), findsOneWidget);

      // Tap Clear
      await tester.tap(find.byTooltip('Clear'));
      await tester.pumpAndSettle();

      expect(find.text('Paste or type your text here...'), findsOneWidget);
      expect(find.text('Paste from clipboard'), findsNothing);
      expect(find.text('Add your content'), findsOneWidget);
    });
  });
}
