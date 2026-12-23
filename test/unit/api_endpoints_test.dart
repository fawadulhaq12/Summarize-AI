import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/core/network/api_endpoints.dart';

void main() {
  test('Android development defaults to device-specific ADB reverse', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(ApiEndpoints.baseUrl, 'http://127.0.0.1:8000/api/v1');
  });
}
