import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../domain/services/study_reminders.dart';
import 'study_plan_provider.dart';

final studyProgressProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, DateTime>((ref, day) async {
      final owner = ref.watch(
        authNotifierProvider.select((auth) => auth.valueOrNull?.id),
      );
      if (owner == null) return const {};
      final api = ref.watch(studyPlanApiProvider);
      final timezone = await StudyReminders.timezone();
      return api.learningProgress(timezone, date: day);
    });
