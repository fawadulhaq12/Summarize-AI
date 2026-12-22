import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/core/widgets/app_feedback.dart';

void main() {
  testWidgets(
    'feedback replaces duplicate notices and keeps Retry accessible',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey<ScaffoldMessengerState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          scaffoldMessengerKey: key,
          home: Scaffold(
            bottomNavigationBar: const SizedBox(
              height: 72,
              key: ValueKey('nav'),
            ),
          ),
        ),
      );
      final messenger = key.currentState!;
      var attempts = 0;
      void show() => messenger.showFeedback(
        'Allow notifications in browser site settings, then try again.',
        tone: FeedbackTone.warning,
        incident: 'permission',
        persistent: true,
        action: SnackBarAction(label: 'Retry', onPressed: () => attempts++),
      );
      show();
      show();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 12));
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(SnackBar)).dy,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byKey(const ValueKey('nav'))).dy,
        ),
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(attempts, 1);
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  test(
    'technical exception details are replaced while readable guidance survives',
    () {
      expect(
        feedbackMessage('DioException: http://localhost/internal'),
        isNot(contains('localhost')),
      );
      expect(
        feedbackMessage('Exception: Could not save your plan.'),
        'Could not save your plan.',
      );
    },
  );
}
