import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/core/network/dio_client.dart';

class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.statuses);
  final List<int?> statuses;
  final List<String?> tokens = [];
  final List<int> bodyLengths = [];
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    tokens.add(options.headers['Authorization'] as String?);
    final bytes = await stream?.fold<int>(
      0,
      (size, chunk) => size + chunk.length,
    );
    bodyLengths.add(bytes ?? 0);
    final status = statuses[calls++];
    if (status == null) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    return ResponseBody.fromString(
      '{}',
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _ReverseAdapter implements HttpClientAdapter {
  int probes = 0;
  int requests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path == '/health') {
      expect(options.headers['Authorization'], isNull);
      probes++;
      return ResponseBody.fromString(
        '{"status":"healthy"}',
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    requests++;
    expect(options.headers['Authorization'], 'Bearer owner');
    if (probes == 0) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'ADB reverse disconnected',
      );
    }
    return ResponseBody.fromString('{}', 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  Dio client(
    _ScriptedAdapter adapter, {
    Future<String?> Function()? token,
    Future<String?> Function(String)? refresh,
  }) {
    final dio = Dio(BaseOptions(baseUrl: 'https://local.test/api/v1'));
    dio.httpClientAdapter = adapter;
    return DioClient(
      dio: dio,
      sessionAccessToken: token,
      refreshAccessToken: refresh,
    ).dio;
  }

  test(
    'shared GET recovers from interruption and stops after one retry',
    () async {
      final recovered = _ScriptedAdapter([null, 200]);
      expect(
        (await client(recovered).get('/study-plans/events')).statusCode,
        200,
      );
      expect(recovered.calls, 2);
      final unavailable = _ScriptedAdapter([503, 503]);
      await expectLater(
        client(unavailable).get('/tasks'),
        throwsA(isA<DioException>()),
      );
      expect(unavailable.calls, 2);
    },
  );

  test(
    'Android requests share one recovery probe and honor cancellation',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final adapter = _ReverseAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
      dio.httpClientAdapter = adapter;
      DioClient(dio: dio, sessionAccessToken: () async => 'owner');
      final cancelled = CancelToken();
      final one = dio.get<dynamic>(
        '/study-plans/events',
        cancelToken: cancelled,
      );
      final two = dio.get<dynamic>('/tasks');
      final wasCancelled = expectLater(
        one,
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));
      cancelled.cancel();
      await wasCancelled;
      expect((await two).statusCode, 200);
      expect(adapter.probes, 1);
      expect(adapter.requests, 3);
    },
  );

  test(
    'shared GET refreshes rejected token once and does not replay writes',
    () async {
      final adapter = _ScriptedAdapter([401, 200]);
      var refreshes = 0;
      final dio = client(
        adapter,
        token: () async => 'expired',
        refresh: (rejected) async {
          expect(rejected, 'expired');
          refreshes++;
          return 'renewed';
        },
      );
      expect((await dio.get('/tasks')).statusCode, 200);
      expect(adapter.tokens, ['Bearer expired', 'Bearer renewed']);
      expect(refreshes, 1);
      final write = _ScriptedAdapter([503]);
      await expectLater(
        client(write).post('/tasks', data: {'title': 'Read'}),
        throwsA(isA<DioException>()),
      );
      expect(write.calls, 1);
    },
  );

  test(
    'failed refresh is a connectivity error rather than a sign-out response',
    () async {
      final adapter = _ScriptedAdapter([401]);
      final dio = client(
        adapter,
        token: () async => 'expired',
        refresh: (_) async {
          throw StateError('network unavailable');
        },
      );
      await expectLater(
        dio.get('/tasks'),
        throwsA(
          isA<DioException>().having(
            (error) => error.type,
            'type',
            DioExceptionType.connectionError,
          ),
        ),
      );
      expect(adapter.calls, 1);
    },
  );

  test('permission denials and unchanged tokens never cause retries', () async {
    final denied = _ScriptedAdapter([403]);
    await expectLater(
      client(denied).get('/tasks'),
      throwsA(isA<DioException>()),
    );
    expect(denied.calls, 1);
    final expired = _ScriptedAdapter([401]);
    await expectLater(
      client(
        expired,
        token: () async => 'expired',
        refresh: (_) async => 'expired',
      ).get('/tasks'),
      throwsA(isA<DioException>()),
    );
    expect(expired.calls, 1);
  });

  test(
    'retry-safe multipart uploads replay the whole file after a disconnect',
    () async {
      final adapter = _ScriptedAdapter([null, 200]);
      final dio = client(adapter, token: () async => 'owner');
      final response = await dio.post(
        '/study-plans/sources',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes([1, 2, 3], filename: 'notes.pptx'),
        }),
        options: Options(extra: const {DioClient.retrySafe: true}),
      );
      expect(response.statusCode, 200);
      expect(adapter.bodyLengths.first, greaterThan(3));
      expect(adapter.bodyLengths, List.filled(2, adapter.bodyLengths.first));
      expect(adapter.tokens, ['Bearer owner', 'Bearer owner']);
    },
  );

  test(
    'retry-safe plan creation refreshes once and preserves the submission ID',
    () async {
      final expired = _ScriptedAdapter([401, 202]);
      final submissions = <Object?>[];
      final dio =
          client(
              expired,
              token: () async => 'expired',
              refresh: (_) async => 'fresh',
            )
            ..interceptors.add(
              InterceptorsWrapper(
                onRequest: (request, handler) {
                  submissions.add(request.data);
                  handler.next(request);
                },
              ),
            );
      final data = {'id': 'stable-plan-id'};
      final response = await dio.post(
        '/study-plans/creation-jobs',
        data: data,
        options: Options(extra: const {DioClient.retrySafe: true}),
      );
      expect(response.statusCode, 202);
      expect(submissions, [data, data]);
      expect(expired.tokens, ['Bearer expired', 'Bearer fresh']);
    },
  );
}
