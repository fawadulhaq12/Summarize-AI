import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/core/network/request_failure_message.dart';
import 'package:summarizeai/core/storage/secure_storage_service.dart';

void main() {
  test(
    'separates denied access, unavailable service, timeout and transport',
    () {
      final request = RequestOptions();
      String response(int status) => requestFailureMessage(
        DioException.badResponse(
          statusCode: status,
          requestOptions: request,
          response: Response(requestOptions: request, statusCode: status),
        ),
        'Study Planner',
      );

      expect(response(403), contains('permission'));
      expect(response(404), contains('requested resource'));
      expect(response(429), contains('too many requests'));
      expect(response(503), contains('temporarily unavailable'));
      expect(
        requestFailureMessage(
          DioException(
            requestOptions: request,
            type: DioExceptionType.receiveTimeout,
          ),
          'Study Planner',
        ),
        contains('too long'),
      );
      expect(
        requestFailureMessage(
          DioException(
            requestOptions: request,
            type: DioExceptionType.connectionError,
          ),
          'Study Planner',
        ),
        contains('connect to'),
      );
    },
  );

  test(
    'requests use the active session before the persisted fallback',
    () async {
      final storage = SecureStorageService(useFallback: true);
      await storage.saveTokens(accessToken: 'persisted');
      final dio = Dio();
      String? activeToken = 'renewed';
      final client = DioClient(
        dio: dio,
        secureStorageService: storage,
        sessionAccessToken: () async => activeToken,
      );
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.resolve(
              Response(
                requestOptions: options,
                data: options.headers['Authorization'],
              ),
            );
          },
        ),
      );

      expect((await client.dio.get('/tasks')).data, 'Bearer renewed');
      activeToken = null;
      expect((await client.dio.get('/tasks')).data, 'Bearer persisted');
      activeToken = '';
      expect((await client.dio.get('/tasks')).data, isNull);
    },
  );
}
