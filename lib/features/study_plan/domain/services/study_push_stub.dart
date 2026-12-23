import 'package:dio/dio.dart';

bool get studyPushSupported => false;
void Function() listenForStudyQuizProgress(void Function(String) listener) =>
    () {};
Future<void> enableStudyPush(Dio client, String owner) async {}
Future<void> syncStudyPush(Dio client, String? owner, bool enabled) async {}
Future<void> reconcileTaskPush(String? owner, Map<String, int> tasks) async {}
