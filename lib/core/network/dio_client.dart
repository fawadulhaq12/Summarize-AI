import 'package:dio/dio.dart';
import '../storage/secure_storage_service.dart';
import 'api_endpoints.dart';

/// Preconfigured Dio client with interceptors for bearer token injection and FastAPI error parsing.
class DioClient {
  final Dio _dio;
  final SecureStorageService? _secureStorage;

  DioClient({Dio? dio, SecureStorageService? secureStorageService})
      : _secureStorage = secureStorageService,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: ApiEndpoints.baseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 15),
                headers: {
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Automatically inject Authorization: Bearer <access_token>
          if (_secureStorage != null) {
            final token = await _secureStorage.getAccessToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) {
          // Parse FastAPI error responses ({ "detail": "..." }) into readable messages
          String? customMessage;
          final responseData = error.response?.data;

          if (responseData is Map<String, dynamic> && responseData.containsKey('detail')) {
            final detail = responseData['detail'];
            if (detail is String) {
              customMessage = detail;
            } else if (detail is List) {
              // FastAPI Pydantic validation error format: [{"msg": "...", "loc": ...}]
              customMessage = detail
                  .map((e) => e is Map ? (e['msg'] ?? e.toString()) : e.toString())
                  .join(', ');
            }
          }

          if (customMessage != null && customMessage.isNotEmpty) {
            final modifiedError = DioException(
              requestOptions: error.requestOptions,
              response: error.response,
              type: error.type,
              error: customMessage,
              message: customMessage,
            );
            return handler.next(modifiedError);
          }

          return handler.next(error);
        },
      ),
    );
  }

  Dio get dio => _dio;
}
