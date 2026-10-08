import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/features/action_items/domain/models/action_item_model.dart';
import 'package:summarizeai/features/action_items/presentation/widgets/action_item_card.dart';
import 'package:summarizeai/features/dashboard/presentation/widgets/mode_switcher.dart';
import 'package:summarizeai/features/dashboard/presentation/widgets/quick_summarizer_card.dart';
import 'package:summarizeai/features/profile/domain/models/user_experience_mode.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_source.dart';
import 'package:summarizeai/features/summarizer/presentation/widgets/summary_action_card.dart';
import 'package:summarizeai/features/summarizer/presentation/widgets/summary_source_header.dart';

Widget createTestableWidget(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  group('Phase 3: QuickSummarizerCard Widget Tests', () {
    testWidgets('Renders all input elements, buttons, and initial counters', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestableWidget(
          QuickSummarizerCard(onSummarize: (_) {}, onUploadDocument: () {}),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Quick Summarizer'), findsOneWidget);
      expect(
        find.text(
          'Paste notes, an article, or meeting notes to get an instant summary',
        ),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Upload Document'), findsOneWidget);
      expect(find.text('Summarize'), findsOneWidget);
      expect(find.text('0 chars • ~0 words'), findsOneWidget);
    });

    testWidgets('Shows validation error when submitting empty text', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestableWidget(
          QuickSummarizerCard(onSummarize: (_) {}, onUploadDocument: () {}),
        ),
      );
      await tester.pumpAndSettle();

      final summarizeBtn = find.text('Summarize');
      await tester.tap(summarizeBtn);
      await tester.pumpAndSettle();

      expect(find.text('Please enter some text to summarize'), findsOneWidget);
    });

    testWidgets('Updates character and word counts on input and handles clear', (
      tester,
    ) async {
      String? submittedText;
      await tester.pumpWidget(
        createTestableWidget(
          QuickSummarizerCard(
            onSummarize: (text) {
              submittedText = text;
            },
            onUploadDocument: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textField = find.byType(TextField);
      const testContent =
          'Artificial Intelligence is revolutionizing software engineering workflows.';
      await tester.enterText(textField, testContent);
      await tester.pumpAndSettle();

      expect(
        find.text('${testContent.length} chars • ~7 words'),
        findsOneWidget,
      );

      // Submit
      await tester.tap(find.text('Summarize'));
      await tester.pumpAndSettle();
      expect(submittedText, testContent);

      // Clear button
      final clearBtn = find.byIcon(Icons.clear_rounded);
      expect(clearBtn, findsOneWidget);
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();

      expect(find.text('0 chars • ~0 words'), findsOneWidget);
    });
  });

  group('Phase 3: Mode Switcher Widget Tests', () {
    testWidgets(
      'ModeSwitcher displays Study and Work options and triggers callback on change',
      (tester) async {
        UserExperienceMode currentMode = UserExperienceMode.study;

        await tester.pumpWidget(
          ProviderScope(
            child: StatefulBuilder(
              builder: (context, setState) {
                return MaterialApp(
                  theme: AppTheme.lightTheme,
                  home: Scaffold(
                    body: ModeSwitcher(
                      currentMode: currentMode,
                      onModeChanged: (newMode) {
                        setState(() {
                          currentMode = newMode;
                        });
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Study'), findsOneWidget);
        expect(find.text('Work'), findsOneWidget);

        // Tap Work Mode
        await tester.tap(find.text('Work'));
        await tester.pumpAndSettle();

        expect(currentMode, UserExperienceMode.work);
      },
    );
  });

  group('Phase 3: SummarySourceHeader & Action Cards Widget Tests', () {
    testWidgets('SummarySourceHeader displays truthful pasted text metadata', (
      tester,
    ) async {
      final pastedSource = SummarySource.fromPastedText(
        id: 'text-truth-1',
        text: 'Lorem ipsum dolor sit amet, consectetur adipiscing elit.',
      );

      await tester.pumpWidget(
        createTestableWidget(SummarySourceHeader(source: pastedSource)),
      );
      await tester.pumpAndSettle();

      expect(find.text('PASTED TEXT'), findsOneWidget);
      expect(find.textContaining('Direct Text'), findsOneWidget);
      expect(find.textContaining('56 chars'), findsOneWidget);
      // Ensure no fake PDF metadata is present
      expect(find.textContaining('PDF'), findsNothing);
      expect(find.textContaining('pages'), findsNothing);
    });

    testWidgets(
      'SummaryActionCard renders badge, title, subtitle, and responds to taps',
      (tester) async {
        bool tapped = false;

        await tester.pumpWidget(
          createTestableWidget(
            SummaryActionCard(
              title: 'Extract Action Items',
              subtitle: 'Pull deliverables and assignees directly',
              icon: Icons.checklist_rounded,
              iconColor: const Color(0xFF8B5CF6),
              bgColor: const Color(0xFFF5F3FF),
              badge: 'Work Mode',
              onTap: () {
                tapped = true;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Extract Action Items'), findsOneWidget);
        expect(
          find.text('Pull deliverables and assignees directly'),
          findsOneWidget,
        );
        expect(find.text('Work Mode'), findsOneWidget);

        await tester.tap(find.text('Extract Action Items'));
        await tester.pumpAndSettle();

        expect(tapped, isTrue);
      },
    );
  });

  group('Phase 3: ActionItemCard Widget Tests', () {
    testWidgets(
      'ActionItemCard renders title, priority, status and triggers selection toggle',
      (tester) async {
        bool? toggledSelection;

        const item = ActionItem(
          id: 'act-test',
          summaryId: 's-1',
          title: 'Review production rollout checklist',
          description: 'Verify datadog alerts and rollbacks',
          priority: ActionItemPriority.high,
          status: ActionItemStatus.proposed,
          isSelected: false,
          sourceReference: ActionItemSourceReference(
            section: 'DevOps Sync',
            excerpt: 'Verify datadog alerts and rollbacks',
          ),
        );

        await tester.pumpWidget(
          createTestableWidget(
            ActionItemCard(
              item: item,
              onSelected: (val) {
                toggledSelection = val;
              },
              onEdit: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Review production rollout checklist'),
          findsOneWidget,
        );
        expect(
          find.text('Verify datadog alerts and rollbacks'),
          findsOneWidget,
        );
        expect(find.text('High Priority'), findsOneWidget);

        // Tap checkbox to select
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();

        expect(toggledSelection, isTrue);
      },
    );
  });
}
