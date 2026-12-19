import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/network/dio_client.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../core/storage/storage_service.dart';
import '../../core/supabase/supabase_config.dart';
import '../../features/authentication/data/datasources/auth_local_datasource.dart';
import '../../features/authentication/data/repositories/auth_repository_impl.dart';
import '../../features/authentication/domain/repositories/auth_repository.dart';
import '../../features/authentication/presentation/providers/auth_provider.dart';
import '../../features/dashboard/data/repositories/dashboard_repository_impl.dart';
import '../../features/dashboard/domain/repositories/dashboard_repository.dart';
import '../../features/notifications/data/repositories/notifications_repository_impl.dart';
import '../../features/notifications/data/repositories/study_notifications_repository.dart';
import '../../features/notifications/domain/entities/notification_entity.dart';
import '../../features/tasks/data/repositories/api_tasks_repository.dart';
import '../../features/tasks/domain/models/task_model.dart';
import '../../features/summarizer/data/repositories/summarizer_repository_impl.dart';
import '../../features/summarizer/domain/models/summary_model.dart';
import '../../app/router/route_paths.dart';
import '../../features/study_plan/data/repositories/api_study_plan_repository.dart';
import '../../features/notifications/domain/repositories/notifications_repository.dart';

/// StorageService provider. Overridden in main() after async initialization.
final storageServiceProvider = Provider<StorageService>((ref) {
  throw UnimplementedError(
    'StorageService must be overridden in ProviderScope',
  );
});

final secureStorageServiceProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  if (SupabaseConfig.isConfigured) {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }
  return null;
});

final dioClientProvider = Provider<DioClient>((ref) {
  final secureStorage = ref.watch(secureStorageServiceProvider);
  final auth = ref.watch(supabaseClientProvider)?.auth;
  Future<AuthResponse>? refreshInProgress;
  return DioClient(
    secureStorageService: secureStorage,
    sessionAccessToken: auth == null
        ? null
        : () async {
            final session = auth.currentSession;
            if (session == null) return null;
            if (session.isExpired && session.refreshToken != null) {
              try {
                final pending = refreshInProgress ??= auth
                    .refreshSession()
                    .whenComplete(() {
                      refreshInProgress = null;
                    });
                final refreshed = await pending.timeout(const Duration(seconds: 10));
                final current = refreshed.session;
                if (current != null && auth.currentSession?.user.id == current.user.id) {
                  await secureStorage.saveTokens(accessToken: current.accessToken, refreshToken: current.refreshToken);
                }
              } catch (_) {
                // Let the request report connectivity or a rejected session normally.
              }
            }
            return auth.currentSession?.accessToken ?? '';
          },
  );
});

final authLocalDataSourceProvider = Provider<AuthLocalDataSource>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return AuthLocalDataSourceImpl(storage);
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final localDataSource = ref.watch(authLocalDataSourceProvider);
  final dioClient = ref.watch(dioClientProvider);
  final secureStorage = ref.watch(secureStorageServiceProvider);
  final supabaseClient = ref.watch(supabaseClientProvider);
  return AuthRepositoryImpl(
    localDataSource,
    dioClient,
    secureStorage,
    supabaseClient: supabaseClient,
  );
});

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  final user = ref.watch(
    authNotifierProvider.select((auth) => auth.valueOrNull),
  );
  return DashboardRepositoryImpl(user: user);
});

final notificationsRepositoryProvider = Provider<NotificationsRepository>((
  ref,
) {
  final owner = ref.watch(
    authNotifierProvider.select((auth) => auth.valueOrNull?.id),
  );
  final dio = ref.watch(dioClientProvider);
  return StudyNotificationsRepository(
    ApiStudyPlanRepository(dio),
    NotificationsRepositoryImpl(
      owner: owner,
      storage: ref.watch(storageServiceProvider),
      load: () async {
        if (owner == null) return [];
        final records = await Future.wait<Object>([
          ApiTasksRepository(dio, owner: owner).getTasks(),
          SummarizerRepositoryImpl(dio).getRecentSummaries(),
        ]);
        final now = DateTime.now();
        final tasks = records[0] as List<TaskModel>;
        final summaries = records[1] as List<SummaryModel>;
        return [
          for (final task in tasks.where(
            (task) =>
                !task.isCompleted &&
                task.reminderAt != null &&
                !task.reminderAt!.isAfter(now),
          ))
            NotificationEntity(
              id: 'task:${task.id}:${task.reminderAt!.millisecondsSinceEpoch}',
              title: 'Task reminder',
              message: task.title,
              type: NotificationType.task,
              timestamp: task.reminderAt!,
              actionRoute: RoutePaths.tasks,
            ),
          for (final summary in summaries)
            NotificationEntity(
              id: 'summary:${summary.id}',
              title: 'Summary ready',
              message: summary.documentTitle,
              type: NotificationType.document,
              timestamp: summary.createdAt,
              actionRoute: RoutePaths.generatedSummary.replaceFirst(
                ':id',
                summary.id,
              ),
            ),
        ];
      },
    ),
  );
});
