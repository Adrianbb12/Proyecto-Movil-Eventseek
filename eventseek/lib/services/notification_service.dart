import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

  /// Hitos notificados para evitar spam (ej: "ev123_120m", "ev123_60m", "ev123_30m")
  final Set<String> _notifiedMilestones = {};
  RealtimeChannel? _realtimeChannel;
  Timer? _timer;
  bool _listening = false;

  /// Clave global opcional para mostrar SnackBar in-app al recibir notificación en vivo
  GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey;

  List<NotificationItem> get notifications => notificationsNotifier.value;
  int get unreadCount => notifications.where((n) => !n.isRead).length;

  String _storageKey(String key) {
    final uid = supabase.auth.currentUser?.id ?? 'local_user';
    return 'eventseek_notif_${key}_$uid';
  }

  /// Inicializa cargando las notificaciones guardadas en disco e inicia listeners
  Future<void> init({GlobalKey<ScaffoldMessengerState>? messengerKey}) async {
    if (messengerKey != null) {
      scaffoldMessengerKey = messengerKey;
    }

    await _loadFromLocalStorage();

    if (_listening) return;
    _listening = true;

    _subscribeToEventRealtime();
    _startPeriodicChecks();
  }

  /// Carga notificaciones guardadas previamente en SharedPreferences
  Future<void> _loadFromLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final itemsRaw = prefs.getStringList(_storageKey('items')) ?? [];
      final milestonesRaw =
          prefs.getStringList(_storageKey('milestones')) ?? [];

      if (itemsRaw.isNotEmpty) {
        final items = <NotificationItem>[];
        for (final raw in itemsRaw) {
          try {
            final map = jsonDecode(raw) as Map<String, dynamic>;
            items.add(NotificationItem.fromJson(map));
          } catch (_) {}
        }
        notificationsNotifier.value = items;
      }

      if (milestonesRaw.isNotEmpty) {
        _notifiedMilestones.addAll(milestonesRaw);
      }
    } catch (e) {
      debugPrint('Aviso: Error cargando notificaciones locales: $e');
    }
  }

  /// Persiste la lista de notificaciones e hitos en SharedPreferences
  Future<void> _saveToLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final itemsRaw = notificationsNotifier.value
          .map((n) => jsonEncode(n.toJson()))
          .toList();
      await prefs.setStringList(_storageKey('items'), itemsRaw);
      await prefs.setStringList(
          _storageKey('milestones'), _notifiedMilestones.toList());
    } catch (e) {
      debugPrint('Aviso: Error guardando notificaciones locales: $e');
    }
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

      // Solo notificamos si el usuario tiene este evento en favoritos o asistirá
      final isFav = _favoritesService.isFavorite(eventId);
      final isAtt = _favoritesService.isAttending(eventId);
      if (!isFav && !isAtt) return;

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

  /// Inicia el chequeo periódico tanto de eventos a los que se asistirá como favoritos
  void _startPeriodicChecks() {
    _timer?.cancel();

    // Verificación inicial inmediata
    checkUpcomingAttendanceEvents();
    checkUpcomingFavorites();

    // Revisión automática cada 30 segundos
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      checkUpcomingAttendanceEvents();
      checkUpcomingFavorites();
    });
  }

  /// Revisa y dispara notificaciones para eventos a los que se confirmó asistencia:
  /// - 2 horas antes (entre 61 y 120 minutos)
  /// - 1 hora antes (entre 31 y 60 minutos)
  /// - 30 minutos antes (entre 1 y 30 minutos)
  Future<void> checkUpcomingAttendanceEvents([List<EventModel>? events]) async {
    try {
      final attendingEvents = events != null
          ? events.where((e) => _favoritesService.isAttending(e.id)).toList()
          : await _favoritesService.fetchAttendingEvents();
      _evaluateAttendanceMilestones(attendingEvents);
    } catch (_) {}
  }

  void _evaluateAttendanceMilestones(List<EventModel> events) {
    final now = DateTime.now();

    for (final e in events) {
      if (!_favoritesService.isAttending(e.id)) continue;
      if (e.startDate == null) continue;

      final diff = e.startDate!.difference(now);
      if (diff.isNegative) continue; // Ya comenzó o finalizó

      final minutes = diff.inMinutes;
      final place = e.place.isNotEmpty ? e.place : 'el lugar del evento';

      // Hito 1: 2 horas antes (entre 61 y 120 minutos)
      final key120 = '${e.id}_120m';
      if (minutes <= 120 && minutes > 60) {
        if (!_notifiedMilestones.contains(key120)) {
          _notifiedMilestones.add(key120);
          _saveToLocalStorage();
          addNotification(
            NotificationItem(
              id: 'att_120m_${e.id}_${DateTime.now().millisecondsSinceEpoch}',
              eventId: e.id,
              eventName: e.name,
              title: '⏰ En 2 horas: ¡Evento programado!',
              message:
                  '"${e.name}" comenzará en 2 horas en $place. ¡Ve preparándote!',
              type: NotificationType.attendance,
              timestamp: DateTime.now(),
            ),
          );
        }
      }

      // Hito 2: 1 hora antes (entre 31 y 60 minutos)
      final key60 = '${e.id}_60m';
      if (minutes <= 60 && minutes > 30) {
        _notifiedMilestones.add(key120); // Marcar anterior si entró directo en este rango
        if (!_notifiedMilestones.contains(key60)) {
          _notifiedMilestones.add(key60);
          _saveToLocalStorage();
          addNotification(
            NotificationItem(
              id: 'att_60m_${e.id}_${DateTime.now().millisecondsSinceEpoch}',
              eventId: e.id,
              eventName: e.name,
              title: '⏰ En 1 hora: ¡Tu evento iniciará pronto!',
              message:
                  '"${e.name}" comenzará en 1 hora en $place. Revisa tus rutas y tiempos.',
              type: NotificationType.attendance,
              timestamp: DateTime.now(),
            ),
          );
        }
      }

      // Hito 3: Media hora antes (entre 1 y 30 minutos)
      final key30 = '${e.id}_30m';
      if (minutes <= 30 && minutes > 0) {
        _notifiedMilestones.add(key120);
        _notifiedMilestones.add(key60);
        if (!_notifiedMilestones.contains(key30)) {
          _notifiedMilestones.add(key30);
          _saveToLocalStorage();
          addNotification(
            NotificationItem(
              id: 'att_30m_${e.id}_${DateTime.now().millisecondsSinceEpoch}',
              eventId: e.id,
              eventName: e.name,
              title: '🚨 ¡Faltan 30 minutos!',
              message:
                  '"${e.name}" iniciará en 30 minutos. ¡Es momento de salir hacia $place!',
              type: NotificationType.attendance,
              timestamp: DateTime.now(),
            ),
          );
        }
      }
    }
  }

  /// Verifica eventos favoritos generales que están a 2 horas o menos de comenzar
  Future<void> checkUpcomingFavorites([List<EventModel>? events]) async {
    try {
      final favEvents = events != null
          ? events.where((e) => _favoritesService.isFavorite(e.id)).toList()
          : await _favoritesService.fetchFavoriteEvents();
      checkEventsStartingSoon(favEvents);
    } catch (_) {}
  }

  /// Evalúa una lista de eventos favoritos generales y avisa proximidad
  void checkEventsStartingSoon(List<EventModel> events) {
    final now = DateTime.now();

    for (final e in events) {
      if (!_favoritesService.isFavorite(e.id)) continue;
      // Si ya está en asistencia, el flujo de asistencia maneja las alertas de 2h/1h/30m
      if (_favoritesService.isAttending(e.id)) continue;
      if (e.startDate == null) continue;

      final diff = e.startDate!.difference(now);
      if (!diff.isNegative && diff.inMinutes <= 120 && diff.inMinutes > 0) {
        final keySoon = '${e.id}_fav_soon';
        if (!_notifiedMilestones.contains(keySoon)) {
          _notifiedMilestones.add(keySoon);
          _saveToLocalStorage();

          final timeText = diff.inMinutes > 60
              ? 'en aprox. ${(diff.inMinutes / 60).toStringAsFixed(0)} hora(s)'
              : 'en ${diff.inMinutes} minutos';

          addNotification(
            NotificationItem(
              id: 'soon_${e.id}_${DateTime.now().millisecondsSinceEpoch}',
              eventId: e.id,
              eventName: e.name,
              title: '⏰ ¡Tu evento favorito comenzará pronto!',
              message:
                  '"${e.name}" iniciará $timeText. ¡Aún puedes confirmar tu asistencia!',
              type: NotificationType.startingSoon,
              timestamp: DateTime.now(),
            ),
          );
        }
      }
    }
  }

  /// Agrega una notificación, persiste en almacenamiento local y muestra aviso in-app
  void addNotification(NotificationItem item) {
    final list = [item, ...notificationsNotifier.value];
    notificationsNotifier.value = list;
    _saveToLocalStorage();

    // SnackBar in-app discreto si la app está en primer plano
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
                        : item.type == NotificationType.attendance
                            ? Icons.alarm_on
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
    _saveToLocalStorage();
  }

  void markAllAsRead() {
    final updated = notificationsNotifier.value
        .map((n) => n.copyWith(isRead: true))
        .toList();
    notificationsNotifier.value = updated;
    _saveToLocalStorage();
  }

  void clearAll() {
    notificationsNotifier.value = [];
    _saveToLocalStorage();
  }

  void dispose() {
    _timer?.cancel();
    if (_realtimeChannel != null) {
      supabase.removeChannel(_realtimeChannel!);
    }
    _listening = false;
  }
}
