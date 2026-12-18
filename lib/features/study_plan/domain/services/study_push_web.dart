import 'dart:convert';
import 'dart:js_interop';

import 'package:dio/dio.dart';

@JS('enableStudyPush')
external JSPromise<JSString> _enable(JSPromise<JSString> key, JSString owner, JSString api, JSBoolean force);

@JS('clearStudyPush')
external JSPromise<JSString> _clear(JSString? owner, JSBoolean enabled);

@JS('ownedStudyPush')
external JSPromise<JSString?> _owned(JSString owner);

@JS('reconcileTaskPush')
external JSPromise<JSAny?> _reconcileTasks(JSString? owner, JSString tasks);

Future<void> reconcileTaskPush(String? owner, Map<String, int> tasks) async {
  await _reconcileTasks(owner?.toJS, jsonEncode(tasks).toJS).toDart;
}

bool get studyPushSupported => true;

Future<void> enableStudyPush(Dio client, String owner, {bool replace = false}) async {
  final key = client.get<Map<String, dynamic>>('/study-push/key').then(
    (result) => (result.data!['key'] as String).toJS,
  );
  final data = await _enable(key.toJS, owner.toJS, client.options.baseUrl.toJS, replace.toJS).toDart;
  try {
    await client.put<void>('/study-push/subscription', data: jsonDecode(data.toDart));
  } catch (_) {
    await _clear(owner.toJS, false.toJS).toDart;
    rethrow;
  }
}

Future<void> syncStudyPush(Dio client, String? owner, bool enabled) async {
  final endpoint = (await _clear(owner?.toJS, enabled.toJS).toDart).toDart;
  if (owner != null && endpoint.isNotEmpty) {
    await client.delete<void>('/study-push/subscription', data: {'endpoint': endpoint});
  }
  if (!enabled || owner == null) return;
  final owned = (await _owned(owner.toJS).toDart)?.toDart;
  if (owned == null) return;
  if (owned.isEmpty) {
    await enableStudyPush(client, owner);
    return;
  }
  final status = await client.post<Map<String, dynamic>>('/study-push/subscription/status',
      data: {'endpoint': owned});
  if (status.data?['registered'] == false) {
    await enableStudyPush(client, owner, replace: true);
  }
}
