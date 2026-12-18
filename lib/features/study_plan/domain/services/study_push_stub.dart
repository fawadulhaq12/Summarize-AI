import 'package:dio/dio.dart';

bool get studyPushSupported => false;
Future<void> enableStudyPush(Dio client, String owner) async {}
Future<void> syncStudyPush(Dio client, String? owner, bool enabled) async {}
Future<void> reconcileTaskPush(String? owner, Map<String, int> tasks) async {}
