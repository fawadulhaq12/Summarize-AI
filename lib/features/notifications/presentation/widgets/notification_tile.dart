import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/learning_category_icon.dart';
import '../../../study_plan/domain/models/study_plan_model.dart';
import '../../domain/entities/notification_entity.dart';

class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
    required this.onRead,
    required this.onDelete,
  });
  final NotificationEntity notification;
  final VoidCallback onTap;
  final VoidCallback onRead;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = AppTypography.of(context);
    final localizations = MaterialLocalizations.of(context);
    final stamp = notification.timestamp.toLocal();
    final now = DateTime.now();
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(stamp),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final timestamp = DateUtils.isSameDay(stamp, now)
        ? time
        : DateUtils.isSameDay(stamp, DateTime(now.year, now.month, now.day - 1))
        ? 'Yesterday'
        : '${localizations.formatShortDate(stamp)} · $time';
    final mode = LearningMode.values
        .where((mode) => mode.name == notification.studyMode)
        .firstOrNull;
    final contextText = notification.documentName?.trim().isNotEmpty == true
        ? notification.documentName!
        : notification.message.trim().isNotEmpty &&
              notification.message != notification.title
        ? notification.message
        : (mode?.label ?? '');
    final category =
        mode?.category ??
        switch (notification.type) {
          NotificationType.study => LearningCategory.system,
          NotificationType.task => LearningCategory.tasks,
          NotificationType.document => LearningCategory.summary,
          NotificationType.system => LearningCategory.system,
        };
    final reminder =
        notification.type == NotificationType.study && mode == null;
    final iconColor = reminder
        ? colors.primaryDarkAccent
        : category.foreground(context);
    final icon = reminder ? Icons.calendar_month_outlined : category.icon;
    final unread = notification.isUnread;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            label: unread ? 'Unread notification' : null,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15, 15, 0, 15),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Color.alphaBlend(
                          iconColor.withValues(alpha: .12),
                          colors.surface,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, size: 23, color: iconColor),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Flexible(
                                child: Text(
                                  notification.title,
                                  style: text.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (unread)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 8,
                                    top: 7,
                                  ),
                                  child: Icon(
                                    Icons.circle,
                                    size: 8,
                                    color: colors.primaryAccent,
                                  ),
                                ),
                            ],
                          ),
                          if (contextText.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              contextText,
                              style: text.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w400,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Text(
                            timestamp,
                            style: text.bodySmall?.copyWith(
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'Notification actions',
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: (action) {
            switch (action) {
              case 'read':
                onRead();
              case 'open':
                onTap();
              case 'delete':
                onDelete();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'read',
              child: Text(unread ? 'Mark as read' : 'Mark as unread'),
            ),
            const PopupMenuItem(
              value: 'open',
              child: Text('Open notification'),
            ),
            const PopupMenuItem(
              value: 'delete',
              child: Text('Delete notification'),
            ),
          ],
        ),
      ],
    );
  }
}
