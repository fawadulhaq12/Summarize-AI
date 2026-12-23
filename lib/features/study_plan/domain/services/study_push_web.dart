import 'dart:convert';
import 'dart:js_interop';

import 'package:dio/dio.dart';
import 'study_push_failure.dart';

@JS('studyPushPermission')
external JSString _permission();

@JS('requestStudyPushPermission')
external JSPromise<JSString> _requestPermission();

@JS('enableStudyPush')
external JSPromise<JSString> _enable(
  JSPromise<JSString> key,
  JSString owner,
  JSString api,
  JSBoolean force,
);

@JS('clearStudyPush')
external JSPromise<JSString> _clear(JSString? owner, JSBoolean enabled);

@JS('ownedStudyPush')
external JSPromise<JSString?> _owned(JSString owner);

@JS('reconcileTaskPush')
external JSPromise<JSAny?> _reconcileTasks(JSString? owner, JSString tasks);

@JS('onStudyQuizProgress')
external JSFunction _onStudyQuizProgress(JSFunction listener);

void Function() listenForStudyQuizProgress(void Function(String) listener) {
  try {
    final unsubscribe = _onStudyQuizProgress(
      ((JSString owner) => listener(owner.toDart)).toJS,
    );
    return () => unsubscribe.callAsFunction();
  } catch (_) {
    return () {};
  }
}

Future<void> reconcileTaskPush(String? owner, Map<String, int> tasks) async {
  await _reconcileTasks(owner?.toJS, jsonEncode(tasks).toJS).toDart;
}

bool get studyPushSupported => true;

final _registration = <String, Future<void>>{};

Future<void> enableStudyPush(Dio client, String owner, {bool replace = false}) {
  return _registration[owner] ??= _register(client, owner, replace)
      .whenComplete(() {
        _registration.remove(owner);
      });
}

Future<void> _register(Dio client, String owner, bool replace) async {
  final String initial;
  try {
    initial = _permission().toDart;
  } catch (_) {
    throw StudyPushFailure.registrationFailed;
  }
  if (initial == 'unsupported') throw StudyPushFailure.unsupported;
  if (initial == 'denied') throw StudyPushFailure.blocked;
  if (initial != 'granted') {
    final decision = (await _requestPermission().toDart).toDart;
    if (decision == 'denied') throw StudyPushFailure.blocked;
    if (decision != 'granted') throw StudyPushFailure.permissionRequired;
  }
  if (!replace) {
    try {
      final existing = (await _owned(owner.toJS).toDart)?.toDart;
      if (existing != null && existing.isNotEmpty) {
        final status = await client.post<Map<String, dynamic>>(
          '/study-push/subscription/status',
          data: {'endpoint': existing},
        );
        if (status.data?['registered'] == true) return;
        replace = true;
      }
    } catch (_) {
      throw StudyPushFailure.serviceUnavailable;
    }
  }
  final JSString key;
  try {
    final response = await client.get<Map<String, dynamic>>('/study-push/key');
    key = (response.data!['key'] as String).toJS;
  } catch (_) {
    throw StudyPushFailure.serviceUnavailable;
  }
  final JSString data;
  try {
    data = await _enable(
      Future.value(key).toJS,
      owner.toJS,
      client.options.baseUrl.toJS,
      replace.toJS,
    ).toDart;
  } catch (_) {
    throw StudyPushFailure.registrationFailed;
  }
  try {
    await client.put<void>(
      '/study-push/subscription',
      data: jsonDecode(data.toDart),
    );
  } catch (_) {
    try {
      await _clear(owner.toJS, false.toJS).toDart;
    } catch (_) {
      // Preserve the registration failure if browser cleanup also fails.
    }
    throw StudyPushFailure.registrationFailed;
  }
}

Future<void> syncStudyPush(Dio client, String? owner, bool enabled) async {
  final endpoint = (await _clear(owner?.toJS, enabled.toJS).toDart).toDart;
  if (owner != null && endpoint.isNotEmpty) {
    await client.delete<void>(
      '/study-push/subscription',
      data: {'endpoint': endpoint},
    );
  }
  if (!enabled || owner == null) return;
  if (_permission().toDart != 'granted') return;
  final owned = (await _owned(owner.toJS).toDart)?.toDart;
  if (owned == null) return;
  if (owned.isEmpty) {
    await enableStudyPush(client, owner);
    return;
  }
  final status = await client.post<Map<String, dynamic>>(
    '/study-push/subscription/status',
    data: {'endpoint': owned},
  );
  if (status.data?['registered'] == false) {
    await enableStudyPush(client, owner, replace: true);
  }
}
