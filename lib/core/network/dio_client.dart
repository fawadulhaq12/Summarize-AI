import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../storage/secure_storage_service.dart';
import 'api_endpoints.dart';

/// Preconfigured Dio client with interceptors for bearer token injection and FastAPI error parsing.
class DioClient {
  /// Opt in only when the server can safely receive the same request twice.
  static const retrySafe = 'retrySafe';
  static const _recoveryProbe = 'backendRecoveryProbe';

  final Dio _dio;
  final SecureStorageService? _secureStorage;
  Future<bool>? _localRecovery;

  DioClient({
    Dio? dio,
    SecureStorageService? secureStorageService,
    Future<String?> Function()? sessionAccessToken,
    Future<String?> Function(String rejectedToken)? refreshAccessToken,
  }) : _secureStorage = secureStorageService,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: ApiEndpoints.baseUrl,
               connectTimeout: const Duration(seconds: 6),
               receiveTimeout: const Duration(seconds: 15),
               headers: {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           ) {
    if (kDebugMode) {
      debugPrint('Summarize AI API: ${_dio.options.baseUrl}');
    }
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.extra[_recoveryProbe] == true) {
            return handler.next(options);
          }
          try {
            if ((options.extra['connectionRetry'] != true &&
                    options.extra['sessionRetry'] != true) ||
                options.extra.remove('sessionLookupFailed') == true) {
              final token =
                  await sessionAccessToken?.call() ??
                  await _secureStorage?.getAccessToken();
              if (token != null && token.isNotEmpty) {
                options.headers['Authorization'] = 'Bearer $token';
              }
            }
          } catch (error) {
            options.extra['sessionLookupFailed'] = true;
            return handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
                error: error,
                message:
                    'Could not refresh the session. Check your connection and try again.',
              ),
              true,
            );
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          final request = error.requestOptions;
          if (request.extra[_recoveryProbe] == true) {
            return handler.next(error);
          }
          final read = request.method.toUpperCase() == 'GET';
          final status = error.response?.statusCode;
          final originalHeader = request.headers['Authorization'];
          final retryable =
              read ||
              (request.extra[retrySafe] == true && originalHeader is String);
          final isOwnerMismatch =
              error.response?.data is Map &&
              (error.response!.data as Map)['detail'] ==
                  'Your account changed. Reopen Daily Tasks and try again.';
          if (retryable &&
              status == 401 &&
              !isOwnerMismatch &&
              request.extra['sessionRetry'] != true &&
              refreshAccessToken != null &&
              originalHeader is String &&
              originalHeader.startsWith('Bearer ')) {
            try {
              final refreshed = await refreshAccessToken(
                originalHeader.substring(7),
              );
              if (refreshed != null &&
                  refreshed.isNotEmpty &&
                  'Bearer $refreshed' != originalHeader) {
                request.extra['sessionRetry'] = true;
                request.headers['Authorization'] = 'Bearer $refreshed';
                return handler.resolve(await _retry(request));
              }
            } on DioException catch (retryError) {
              return handler.next(retryError);
            } catch (refreshError) {
              return handler.next(
                DioException(
                  requestOptions: request,
                  type: DioExceptionType.connectionError,
                  message:
                      'Could not refresh the session. Check your connection and try again.',
                  error: refreshError,
                ),
              );
            }
          }
          final transient =
              const {
                DioExceptionType.connectionError,
                DioExceptionType.connectionTimeout,
                DioExceptionType.receiveTimeout,
              }.contains(error.type) ||
              const {502, 503, 504}.contains(status);
          if (retryable &&
              transient &&
              request.extra['connectionRetry'] != true &&
              request.cancelToken?.isCancelled != true) {
            request.extra['connectionRetry'] = true;
            final localTransportFailure =
                error.response == null &&
                request.extra['sessionLookupFailed'] != true &&
                ApiEndpoints.usesAndroidReverse(request.uri) &&
                (error.type == DioExceptionType.connectionError ||
                    error.type == DioExceptionType.connectionTimeout);
            final recovery = localTransportFailure
                ? _waitForLocalBackend()
                : Future<bool>.delayed(
                    const Duration(milliseconds: 400),
                    () => true,
                  );
            final cancel = request.cancelToken;
            final available = cancel == null
                ? await recovery
                : await Future.any([
                    recovery,
                    cancel.whenCancel.then((_) => false),
                  ]);
            if (cancel?.isCancelled == true) {
              return handler.next(cancel!.cancelError!);
            }
            if (!available) return handler.next(error);
            try {
              return handler.resolve(await _retry(request));
            } on DioException catch (retryError) {
              return handler.next(retryError);
            }
          }
          if (kDebugMode) {
            final path = error.requestOptions.path;
            final service = path.split('/').skip(1).firstOrNull;
            if (service == 'tasks' || service == 'study-plans') {
              debugPrint(
                'API $service ${error.requestOptions.method} '
                '${error.type.name} HTTP ${error.response?.statusCode ?? '-'}',
              );
            }
          }
          // Parse FastAPI error responses ({ "detail": "..." }) into readable messages
          String? customMessage;
          final responseData = error.response?.data;

          if (responseData is Map<String, dynamic> &&
              responseData.containsKey('detail')) {
            final detail = responseData['detail'];
            if (detail is String) {
              customMessage = detail;
            } else if (detail is List) {
              // FastAPI Pydantic validation error format: [{"msg": "...", "loc": ...}]
              customMessage = detail
                  .map(
                    (e) => e is Map ? (e['msg'] ?? e.toString()) : e.toString(),
                  )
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

  Future<bool> _waitForLocalBackend() => _localRecovery ??= _probeLocalBackend()
      .whenComplete(() => _localRecovery = null);

  Future<bool> _probeLocalBackend() async {
    // A local FastAPI restart can outlast one ADB reconnection cycle.
    const budget = Duration(seconds: 50);
    final elapsed = Stopwatch()..start();
    if (kDebugMode) debugPrint('Waiting for the local Android API to recover.');
    for (final delay in const [
      300,
      800,
      1600,
      2400,
      3600,
      4800,
      6500,
      8000,
      8000,
      8000,
    ]) {
      final pause = Duration(milliseconds: delay);
      if (elapsed.elapsed + pause >= budget) break;
      await Future<void>.delayed(pause);
      try {
        final probe =
            Options(
                  extra: const {_recoveryProbe: true},
                  headers: {'Authorization': null},
                  receiveTimeout: const Duration(milliseconds: 850),
                  followRedirects: false,
                )
                .compose(_dio.options, '/health')
                .copyWith(connectTimeout: const Duration(milliseconds: 850));
        probe.headers.remove('Authorization');
        final response = await _dio.fetch<dynamic>(probe);
        final data = response.data;
        if (data is Map && data['status'] == 'healthy') return true;
      } on DioException {
        // The host monitor may still be restoring the reverse mapping.
      }
    }
    return false;
  }

  Future<Response<dynamic>> _retry(RequestOptions request) {
    final data = request.data;
    if (data is! FormData) return _dio.fetch<dynamic>(request);
    return _dio.fetch<dynamic>(
      request.copyWith(
        data: data.clone(),
        headers: {...request.headers}..remove(Headers.contentLengthHeader),
      ),
    );
  }
}
