import 'package:dio/dio.dart';

import 'browser_connectivity.dart';

String requestFailureMessage(DioException error, String service) {
  final response = error.response;
  if (response != null) {
    return switch (response.statusCode ?? 0) {
      403 => 'You don’t have permission to access $service.',
      404 => '$service could not find the requested resource.',
      429 => '$service is receiving too many requests. Wait and try again.',
      >= 500 => '$service is temporarily unavailable. Please try again.',
      _ => '$service couldn’t complete the request. Please try again.',
    };
  }
  if (browserIsOffline) return 'You’re offline. Reconnect and try again.';
  return switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout =>
      '$service took too long to respond. Please try again.',
    DioExceptionType.connectionError || DioExceptionType.badCertificate =>
      'Couldn’t connect to $service. Check that the service is running and try again.',
    _ => '$service sent an unexpected response. Please try again.',
  };
}
