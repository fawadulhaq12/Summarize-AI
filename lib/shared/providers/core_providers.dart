import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/network/dio_client.dart';
import '../../core/network/api_endpoints.dart';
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
import '../../features/tasks/domain/services/task_reminders.dart';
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
  Future<String?> refreshSession(String owner) async {
    if (auth == null || auth.currentSession?.user.id != owner) return null;
    try {
      final pending = refreshInProgress ??= auth.refreshSession().whenComplete(
        () {
          refreshInProgress = null;
        },
      );
      final refreshed = await pending.timeout(const Duration(seconds: 10));
      final current = refreshed.session;
      if (current == null ||
          current.user.id != owner ||
          auth.currentSession?.user.id != owner) {
        return null;
      }
      await secureStorage.saveTokens(
        accessToken: current.accessToken,
        refreshToken: current.refreshToken,
      );
      return current.accessToken;
    } on AuthException catch (error) {
      // A rejected refresh token requires sign-in. Network and server errors
      // propagate to Dio as connectivity errors, rather than logging out.
      if (const {'400', '401', '403'}.contains(error.statusCode)) return null;
      rethrow;
    }
  }

  return DioClient(
    secureStorageService: secureStorage,
    sessionAccessToken: auth == null
        ? null
        : () async {
            final session = auth.currentSession;
            if (session == null) return null;
            if (session.isExpired && session.refreshToken != null) {
              final refreshed = await refreshSession(session.user.id);
              if (refreshed != null) return refreshed;
            }
            return auth.currentSession?.user.id == session.user.id
                ? auth.currentSession?.accessToken
                : '';
          },
    refreshAccessToken: auth == null
        ? null
        : (rejectedToken) async {
            final session = auth.currentSession;
            if (session == null) return null;
            // Bind retries to the original signed-in account. Decoding the subject
            // here only identifies the account; the API still verifies the JWT.
            try {
              final payload = rejectedToken.split('.')[1];
              final claims =
                  jsonDecode(
                        utf8.decode(
                          base64Url.decode(base64Url.normalize(payload)),
                        ),
                      )
                      as Map;
              if (claims['sub'] != session.user.id) return null;
            } catch (_) {
              return null;
            }
            if (session.accessToken != rejectedToken && !session.isExpired) {
              return session.accessToken;
            }
            return refreshSession(session.user.id);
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
      remote: dio.dio,
      load: () async {
        if (owner == null) return [];
        final tasksApi = ApiTasksRepository(dio, owner: owner);
        final records = await Future.wait<Object>([
          tasksApi.getTasks(),
          SummarizerRepositoryImpl(dio).getRecentSummaries(),
          tasksApi.getReminderHistory(),
          TaskReminders.history(owner),
        ]);
        final tasks = records[0] as List<TaskModel>;
        final summaries = records[1] as List<SummaryModel>;
        final remoteHistory = records[2] as List<Map<String, dynamic>>;
        final nativeHistory = records[3] as List<Map<String, dynamic>>;
        final known = {
          for (final receipt in remoteHistory) receipt['id']: receipt['read'],
        };
        final newReceipts = nativeHistory
            .where(
              (receipt) =>
                  !known.containsKey(receipt['id']) ||
                  (receipt['read'] == true && known[receipt['id']] != true),
            )
            .toList();
        for (var start = 0; start < newReceipts.length; start += 1000) {
          await dio.dio.post(
            '${ApiEndpoints.notifications}/task-receipts',
            data: newReceipts.skip(start).take(1000).toList(),
            options: Options(headers: {'X-Notification-Owner': owner}),
          );
        }
        final reminderHistory = [...remoteHistory, ...nativeHistory];
        final tasksById = {for (final task in tasks) task.id: task};
        return [
          for (final receipt in reminderHistory)
            NotificationEntity(
              id: receipt['id'] as String,
              title: 'Task reminder',
              message:
                  tasksById[receipt['task_id']]?.title ??
                  'This task is no longer available.',
              type: NotificationType.task,
              timestamp: DateTime.parse(receipt['received_at'] as String),
              isRead: receipt['read'] as bool,
              actionRoute: tasksById.containsKey(receipt['task_id'])
                  ? RoutePaths.taskDetails.replaceFirst(
                      ':taskId',
                      Uri.encodeComponent(receipt['task_id'] as String),
                    )
                  : null,
            ),
          for (final summary in summaries)
            NotificationEntity(
              id: 'summary:${summary.id}',
              title: 'Summary ready',
              message: summary.documentTitle,
              type: NotificationType.document,
              timestamp: summary.createdAt,
              isRead: true,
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
