import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_spacing.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/core/services/document_picker_service.dart';
import 'package:summarizeai/core/widgets/app_button.dart';
import 'package:summarizeai/features/documents/domain/models/upload_file_info.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';

void main() {
  Finder continueButton() => find.widgetWithText(AppButton, 'Continue');

  for (final width in [390.0, 900.0]) {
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
              theme: width == 390 ? AppTheme.lightTheme : AppTheme.darkTheme,
              home: const StudyPlanSetupScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final card = tester.getRect(
          find.ancestor(
            of: find.text('Upload Study Material'),
            matching: find.byType(InkWell),
          ),
        );
        final header = tester.getRect(find.text('Add Study Material'));
        final expectedWidth = width == 390 ? width - 2 * AppSpacing.lg : 600.0;
        expect(card.width, expectedWidth);
        expect(card.left, header.left);
        expect(card.center.dx, width / 2);
        expect(tester.getCenter(find.text('Browse Files')).dx, card.center.dx);
        expect(tester.getCenter(continueButton()).dx, width / 2);
        expect(tester.widget<AppButton>(continueButton()).onPressed, isNull);
      },
    );
  }

  testWidgets(
    'retries the same file and enables Continue only after it is saved',
    (tester) async {
      final dio = Dio();
      final repo = ApiStudyPlanRepository(DioClient(dio: dio));
      final requests = <RequestOptions>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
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
      var picks = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studyMaterialPickerProvider.overrideWithValue(() async {
              picks++;
              return DocumentPickerResult(file: file);
            }),
            studyPlanApiProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const StudyPlanSetupScreen(),
          ),
        ),
      );
      await tester.tap(find.text('Browse Files'));
      await tester.pumpAndSettle();
      expect(find.textContaining(file.name), findsOneWidget);
      expect(
        find.textContaining('Study-plan storage is unavailable'),
        findsNothing,
      );
      expect(tester.widget<AppButton>(continueButton()).onPressed, isNull);

      final retry = find.text('Retry');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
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
      expect(tester.widget<AppButton>(continueButton()).onPressed, isNotNull);
      await tester.tap(continueButton());
      await tester.pumpAndSettle();
      expect(find.text('Step 2 of 7'), findsOneWidget);
    },
  );
}
