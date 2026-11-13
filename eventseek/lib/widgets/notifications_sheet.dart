import 'package:flutter/material.dart';

import '../models/event.dart';
import '../models/notification_item.dart';
import '../screens/event_detail_screen.dart';
import '../services/event_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';

class NotificationsSheet extends StatelessWidget {
  const NotificationsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const NotificationsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notifService = NotificationService();

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: AppColors.border, width: 1.5),
            ),
          ),
          child: Column(
            children: [
              // Indicador de arrastre
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Encabezado
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
                child: Row(
                  children: [
                    const Icon(Icons.notifications_active,
                        color: AppColors.cyan, size: 20),
                    const SizedBox(width: 8),
                    const Text(
                      'Notificaciones',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    const Spacer(),
                    ValueListenableBuilder<List<NotificationItem>>(
                      valueListenable: notifService.notificationsNotifier,
                      builder: (_, list, __) {
                        if (list.isEmpty) return const SizedBox.shrink();
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: notifService.markAllAsRead,
                              child: const Text(
                                'Marcar leídas',
                                style: TextStyle(
                                    color: AppColors.cyan, fontSize: 12),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Borrar todas',
                              onPressed: notifService.clearAll,
                              icon: const Icon(Icons.delete_sweep_outlined,
                                  color: AppColors.textDim, size: 20),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const Divider(color: AppColors.border, height: 1),

              // Lista de notificaciones
              Expanded(
                child: ValueListenableBuilder<List<NotificationItem>>(
                  valueListenable: notifService.notificationsNotifier,
                  builder: (context, items, _) {
                    if (items.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: AppColors.field,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: const Icon(
                                  Icons.notifications_none,
                                  size: 32,
                                  color: AppColors.textDim,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'No tienes notificaciones',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Guarda eventos en tus favoritos y te avisaremos sobre su apertura, cambios en la descripción y cuando estén por comenzar.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textDim,
                                  fontSize: 12,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: items.length,
                      separatorBuilder: (_, __) =>
                          const Divider(color: AppColors.border, height: 1),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return _NotificationTile(
                          item: item,
                          onTap: () async {
                            notifService.markAsRead(item.id);
                            if (item.eventId != null) {
                              final event = await EventService()
                                  .fetchEventById(item.eventId!);
                              if (context.mounted && event != null) {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        EventDetailScreen(event: event),
                                  ),
                                );
                              }
                            }
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationItem item;
  final VoidCallback onTap;

  const _NotificationTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    Color iconColor;
    IconData iconData;

    switch (item.type) {
      case NotificationType.statusChange:
        iconColor = AppColors.pink;
        iconData = Icons.celebration;
        break;
      case NotificationType.descriptionChange:
        iconColor = AppColors.purple;
        iconData = Icons.edit_note;
        break;
      case NotificationType.startingSoon:
        iconColor = Colors.amber;
        iconData = Icons.alarm;
        break;
      case NotificationType.attendance:
        iconColor = AppColors.cyan;
        iconData = Icons.check_circle_outline;
        break;
      default:
        iconColor = AppColors.cyan;
        iconData = Icons.info_outline;
    }

    return InkWell(
      onTap: onTap,
      child: Container(
        color: item.isRead
            ? Colors.transparent
            : AppColors.purple.withOpacity(0.08),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: iconColor.withOpacity(0.3)),
              ),
              child: Icon(iconData, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: item.isRead
                                ? FontWeight.w600
                                : FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        item.timeAgo,
                        style: const TextStyle(
                          color: AppColors.textDim,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.message,
                    style: TextStyle(
                      color: item.isRead
                          ? AppColors.textDim
                          : Colors.white.withOpacity(0.9),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (!item.isRead) ...[
              const SizedBox(width: 8),
              Container(
                margin: const EdgeInsets.only(top: 4),
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.cyan,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
