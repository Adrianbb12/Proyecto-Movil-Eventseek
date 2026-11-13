import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/event.dart';
import '../models/notification_item.dart';
import '../supabase_client.dart';
import 'favorites_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final _favoritesService = FavoritesService();

  final ValueNotifier<List<NotificationItem>> notificationsNotifier =
      ValueNotifier<List<NotificationItem>>([]);

  final Set<String> _notifiedStartingSoon = {};
  RealtimeChannel? _realtimeChannel;
  Timer? _timer;
  bool _listening = false;

  /// Clave global opcional para mostrar SnackBar in-app al recibir notificación en vivo
  GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey;

  List<NotificationItem> get notifications => notificationsNotifier.value;
  int get unreadCount => notifications.where((n) => !n.isRead).length;

  void init({GlobalKey<ScaffoldMessengerState>? messengerKey}) {
    if (messengerKey != null) {
      scaffoldMessengerKey = messengerKey;
    }
    if (_listening) return;
    _listening = true;

    _subscribeToEventRealtime();
    _startPeriodicChecks();
  }

  /// Suscripción a cambios en la tabla 'eventos' de Supabase (Realtime)
  void _subscribeToEventRealtime() {
    try {
      _realtimeChannel = supabase
          .channel('public:eventos_realtime')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'eventos',
            callback: (payload) {
              _handleEventUpdate(payload);
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('Aviso: No se pudo conectar a Supabase Realtime ($e).');
    }
  }

  /// Procesa las actualizaciones recibidas en tiempo real
  void _handleEventUpdate(PostgresChangePayload payload) {
    try {
      final newRecord = payload.newRecord;
      final oldRecord = payload.oldRecord;
      final eventId = newRecord['id']?.toString();

      if (eventId == null) return;

      // Solo notificamos si el usuario tiene este evento en favoritos
      if (!_favoritesService.isFavorite(eventId)) return;

      final eventName = newRecord['nombre']?.toString() ?? 'Evento';
      final newDesc = newRecord['descripcion']?.toString();
      final oldDesc = oldRecord['descripcion']?.toString();
      final newStatus = newRecord['estado']?.toString()?.toLowerCase();
      final oldStatus = oldRecord['estado']?.toString()?.toLowerCase();

      // 1. Notificación: Cambio en la descripción
      if (newDesc != null && oldDesc != null && newDesc != oldDesc) {
        addNotification(
          NotificationItem(
            id: 'desc_${eventId}_${DateTime.now().millisecondsSinceEpoch}',
            eventId: eventId,
            eventName: eventName,
            title: 'Descripción modificada',
            message:
                'El organizador de "$eventName" actualizó la descripción del evento.',
            type: NotificationType.descriptionChange,
            timestamp: DateTime.now(),
          ),
        );
      }

      // 2. Notificación: Apertura del evento
      if (newStatus != null &&
          newStatus != oldStatus &&
          (newStatus == 'en curso' ||
              newStatus == 'abierto' ||
              newStatus == 'iniciado')) {
        addNotification(
          NotificationItem(
            id: 'status_${eventId}_${DateTime.now().millisecondsSinceEpoch}',
            eventId: eventId,
            eventName: eventName,
            title: '🎉 ¡Apertura de evento!',
            message:
                '¡El evento "$eventName" ha abierto sus puertas y ya comenzó!',
            type: NotificationType.statusChange,
            timestamp: DateTime.now(),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error procesando payload Realtime: $e');
    }
  }

  /// Revisa periódicamente si algún evento favorito está a punto de iniciar
  void _startPeriodicChecks() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      checkUpcomingFavorites();
    });
  }

  /// Verifica eventos que están a 2 horas o menos de comenzar
  Future<void> checkUpcomingFavorites() async {
    try {
      final favEvents = await _favoritesService.fetchFavoriteEvents();
      checkEventsStartingSoon(favEvents);
    } catch (_) {}
  }

  /// Evalúa una lista de eventos y dispara alerta de proximidad de inicio
  void checkEventsStartingSoon(List<EventModel> events) {
    final now = DateTime.now();

    for (final e in events) {
      if (!_favoritesService.isFavorite(e.id)) continue;
      if (e.startDate == null) continue;

      final diff = e.startDate!.difference(now);
      // Si falta entre 1 minuto y 120 minutos (2 horas)
      if (!diff.isNegative && diff.inMinutes <= 120 && diff.inMinutes > 0) {
        if (!_notifiedStartingSoon.contains(e.id)) {
          _notifiedStartingSoon.add(e.id);

          final timeText = diff.inMinutes > 60
              ? 'en aprox. ${(diff.inMinutes / 60).toStringAsFixed(0)} hora(s)'
              : 'en ${diff.inMinutes} minutos';

          addNotification(
            NotificationItem(
              id: 'soon_${e.id}_${DateTime.now().millisecondsSinceEpoch}',
              eventId: e.id,
              eventName: e.name,
              title: '⏰ ¡Tu evento comenzará pronto!',
              message:
                  '"${e.name}" iniciará $timeText. ¡Prepárate para asistir!',
              type: NotificationType.startingSoon,
              timestamp: DateTime.now(),
            ),
          );
        }
      }
    }
  }

  /// Agrega una notificación y muestra aviso in-app si corresponde
  void addNotification(NotificationItem item) {
    final list = [item, ...notificationsNotifier.value];
    notificationsNotifier.value = list;

    // SnackBar in-app discreto
    if (scaffoldMessengerKey?.currentState != null) {
      scaffoldMessengerKey!.currentState!.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1B1B2A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFF22D3EE), width: 1),
          ),
          content: Row(
            children: [
              Icon(
                item.type == NotificationType.statusChange
                    ? Icons.celebration
                    : item.type == NotificationType.descriptionChange
                        ? Icons.edit_note
                        : Icons.alarm,
                color: const Color(0xFF22D3EE),
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      item.message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF9CA3AF),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  void markAsRead(String id) {
    final updated = notificationsNotifier.value.map((n) {
      if (n.id == id) return n.copyWith(isRead: true);
      return n;
    }).toList();
    notificationsNotifier.value = updated;
  }

  void markAllAsRead() {
    final updated = notificationsNotifier.value
        .map((n) => n.copyWith(isRead: true))
        .toList();
    notificationsNotifier.value = updated;
  }

  void clearAll() {
    notificationsNotifier.value = [];
  }

  void dispose() {
    _timer?.cancel();
    if (_realtimeChannel != null) {
      supabase.removeChannel(_realtimeChannel!);
    }
    _listening = false;
  }
}
