import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/services/study_schedule_rules.dart';

final studyClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
final studyScheduleLeadProvider = Provider<Duration>(
  (ref) => const Duration(
    seconds: int.fromEnvironment(
      'STUDY_SCHEDULE_LEAD_SECONDS',
      defaultValue: 300,
    ),
  ),
);

final studyScheduleTickProvider = StreamProvider.autoDispose<DateTime>((ref) {
  final clock = ref.watch(studyClockProvider);
  final ticks = StreamController<DateTime>();
  ticks.add(clock());
  final timer = Timer.periodic(
    const Duration(seconds: 1),
    (_) => ticks.add(clock()),
  );
  ref.onDispose(() {
    timer.cancel();
    unawaited(ticks.close());
  });
  return ticks.stream;
});

StudyScheduleRules currentStudySchedule(Ref ref) => StudyScheduleRules(
  ref.read(studyClockProvider)(),
  ref.read(studyScheduleLeadProvider),
);
