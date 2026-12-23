import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/core/services/document_picker_service.dart';
import 'package:summarizeai/features/documents/domain/models/upload_file_info.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';
import 'package:summarizeai/features/study_plan/presentation/widgets/study_material_upload_card.dart';

void main() {
  Finder continueButton() => find.byKey(const ValueKey('study-wizard-action'));

  for (final width in [320.0, 390.0, 900.0]) {
    testWidgets(
      'upload card uses the content width on a ${width.toInt()}px viewport',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: width < 900 ? AppTheme.lightTheme : AppTheme.darkTheme,
              home: const StudyPlanSetupScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final card = tester.getRect(find.byType(StudyMaterialUploadCard));
        final header = tester.getRect(find.text('Add study material'));
        final expectedWidth = width < 900 ? width - 40 : 600.0;
        expect(card.width, expectedWidth);
        expect(card.left, header.left);
        expect(card.center.dx, width / 2);
        expect(find.text('Browse files'), findsOneWidget);
        for (final format in ['PDF', 'PPTX', 'DOCX', 'TXT']) {
          expect(find.text(format), findsOneWidget);
        }
        expect(tester.getCenter(continueButton()).dx, width / 2);
        expect(tester.getSize(continueButton()).width, card.width);
        expect(tester.widget<FilledButton>(continueButton()).onPressed, isNull);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'retries the same file and enables Continue only after it is saved',
    (tester) async {
      final dio = Dio();
      final repo = ApiStudyPlanRepository(DioClient(dio: dio));
      final requests = <RequestOptions>[];
      final finishRetry = Completer<void>();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            requests.add(options);
            if (requests.length == 1) {
              handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.badResponse,
                  response: Response(
                    requestOptions: options,
                    statusCode: 503,
                    data: {
                      'detail':
                          'Study-plan storage is unavailable. Please try again.',
                    },
                  ),
                ),
              );
              return;
            }
            options.onSendProgress?.call(50, 100);
            await finishRetry.future;
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'id': 'stored-source',
                  'title': 'Study notes',
                  'word_count': 40,
                  'topics': [
                    {'label': 'Introduction', 'id': 'section-1'},
                  ],
                },
              ),
            );
          },
        ),
      );
      final bytes = Uint8List.fromList([65, 66, 67]);
      final file = UploadFileInfo.fromSelection(
        name: 'study-notes.txt',
        sizeBytes: bytes.length,
        bytes: bytes,
      );
      final replacement = file.copyWith(name: 'replacement.txt');
      var picks = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studyMaterialPickerProvider.overrideWithValue(() async {
              picks++;
              return DocumentPickerResult(file: picks == 1 ? file : replacement);
            }),
            studyPlanApiProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const StudyPlanSetupScreen(),
          ),
        ),
      );
      await tester.ensureVisible(find.text('Browse files'));
      await tester.tap(find.text('Browse files'));
      await tester.pumpAndSettle();
      expect(find.textContaining(file.name), findsOneWidget);
      expect(
        find.textContaining('Study-plan storage is unavailable'),
        findsNothing,
      );
      expect(tester.widget<FilledButton>(continueButton()).onPressed, isNull);

      final retry = find.text('Retry');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Uploading document… 50%'), findsOneWidget);
      expect(tester.widget<FilledButton>(continueButton()).onPressed, isNull);
      requests.last.onSendProgress?.call(100, 100);
      await tester.pump();
      expect(find.text('Preparing document…'), findsOneWidget);
      finishRetry.complete();
      await tester.pumpAndSettle();
      expect(picks, 1);
      expect(requests, hasLength(2));
      for (final request in requests) {
        expect(request.method, 'POST');
        expect(request.path, '/study-plans/sources');
        final upload = (request.data as FormData).files.single;
        expect(upload.key, 'file');
        expect(upload.value.filename, file.name);
        expect(upload.value.length, bytes.length);
      }
      expect(find.text(file.name), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(
        tester.widget<FilledButton>(continueButton()).onPressed,
        isNotNull,
      );
      await tester.tap(continueButton());
      await tester.pumpAndSettle();
      expect(find.text('Step 2 of 7'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text(file.name), findsOneWidget);
      expect(requests, hasLength(2));

      await tester.tap(find.text('Replace'));
      await tester.pumpAndSettle();
      expect(find.text(replacement.name), findsOneWidget);
      expect(requests, hasLength(3));

      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.byType(StudyMaterialUploadCard), findsOneWidget);
      expect(tester.widget<FilledButton>(continueButton()).onPressed, isNull);
    },
  );
}
