import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/event.dart';
import '../supabase_client.dart';
import 'event_service.dart';

class FavoritesService {
  static final FavoritesService _instance = FavoritesService._internal();
  factory FavoritesService() => _instance;
  FavoritesService._internal();

  final _eventService = EventService();

  /// IDs de eventos guardados en favoritos
  final ValueNotifier<Set<String>> favoriteIdsNotifier =
      ValueNotifier<Set<String>>({});

  /// IDs de eventos a los que el usuario confirmó asistencia
  final ValueNotifier<Set<String>> attendingIdsNotifier =
      ValueNotifier<Set<String>>({});

  /// Caché en memoria de eventos completos guardados como favoritos
  final Map<String, EventModel> _eventsCache = {};

  bool _initialized = false;
  int? _cachedUserProfileId;

  Set<String> get favoriteIds => favoriteIdsNotifier.value;
  Set<String> get attendingIds => attendingIdsNotifier.value;

  bool isFavorite(String eventId) => favoriteIds.contains(eventId);
  bool isAttending(String eventId) => attendingIds.contains(eventId);

  String _storageKey(String key) {
    final uid = supabase.auth.currentUser?.id ?? 'local_user';
    return 'eventseek_${key}_$uid';
  }

  /// Inicializa cargando inmediatamente desde almacenamiento local (disco)
  /// y luego sincronizando con Supabase en segundo plano.
  Future<void> init() async {
    if (_initialized) return;
    await _loadFromLocalStorage();
    _loadFromSupabase(); // Sincroniza en segundo plano sin bloquear
    _initialized = true;
  }

  /// Carga instantánea de favoritos desde SharedPreferences
  Future<void> _loadFromLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final favList = prefs.getStringList(_storageKey('fav_ids')) ?? [];
      final attList = prefs.getStringList(_storageKey('att_ids')) ?? [];
      final cachedEventsRaw = prefs.getStringList(_storageKey('events_cache')) ?? [];

      if (favList.isNotEmpty) {
        favoriteIdsNotifier.value = favList.toSet();
      }
      if (attList.isNotEmpty) {
        attendingIdsNotifier.value = attList.toSet();
      }

      // Restaurar eventos serializados de la caché local
      for (final raw in cachedEventsRaw) {
        try {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          final event = EventModel(
            id: map['id'].toString(),
            name: map['name']?.toString() ?? '',
            description: map['description']?.toString() ?? '',
            place: map['place']?.toString() ?? '',
            dateLabel: map['dateLabel']?.toString() ?? '',
            priceLabel: map['priceLabel']?.toString() ?? 'Gratis',
            price: (map['price'] as num?)?.toDouble() ?? 0.0,
            category: map['category']?.toString() ?? 'Otros',
            position: LatLng(
              (map['lat'] as num?)?.toDouble() ?? 19.4326,
              (map['lng'] as num?)?.toDouble() ?? -99.1332,
            ),
            trending: map['trending'] == true,
            status: map['status']?.toString() ?? 'publicado',
            startDate: map['start'] != null
                ? DateTime.tryParse(map['start'].toString())
                : null,
            endDate: map['end'] != null
                ? DateTime.tryParse(map['end'].toString())
                : null,
            isFavorite: true,
            isAttending: attList.contains(map['id'].toString()),
          );
          _eventsCache[event.id] = event;
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('Aviso: Error cargando favoritos locales: $e');
    }
  }

  /// Guarda inmediatamente en disco local
  Future<void> _saveToLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          _storageKey('fav_ids'), favoriteIdsNotifier.value.toList());
      await prefs.setStringList(
          _storageKey('att_ids'), attendingIdsNotifier.value.toList());

      // Guardar también la información básica de los eventos favoritos y a los que se asistirá
      final rawEvents = <String>[];
      final allTrackedIds = favoriteIdsNotifier.value.union(attendingIdsNotifier.value);
      for (final id in allTrackedIds) {
        final ev = _eventsCache[id];
        if (ev != null) {
          rawEvents.add(jsonEncode({
            'id': ev.id,
            'name': ev.name,
            'description': ev.description,
            'place': ev.place,
            'dateLabel': ev.dateLabel,
            'priceLabel': ev.priceLabel,
            'price': ev.price,
            'category': ev.category,
            'lat': ev.position.latitude,
            'lng': ev.position.longitude,
            'trending': ev.trending,
            'status': ev.status,
            'start': ev.startDate?.toIso8601String(),
            'end': ev.endDate?.toIso8601String(),
          }));
        }
      }
      await prefs.setStringList(_storageKey('events_cache'), rawEvents);
    } catch (e) {
      debugPrint('Aviso: Error persistiendo favoritos locales: $e');
    }
  }

  /// Obtiene el id interno del usuario en la tabla `usuarios`
  Future<int?> _getUserProfileId() async {
    final user = supabase.auth.currentUser;
    if (user == null) return null;
    if (_cachedUserProfileId != null) return _cachedUserProfileId;

    try {
      final profile = await supabase
          .from('usuarios')
          .select('id')
          .eq('auth_user_id', user.id)
          .maybeSingle();

      if (profile != null && profile['id'] != null) {
        _cachedUserProfileId = (profile['id'] as num).toInt();
        return _cachedUserProfileId;
      }
    } catch (_) {}
    return null;
  }

  /// Carga o refresca los favoritos desde Supabase y los sincroniza con local
  Future<void> _loadFromSupabase() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    try {
      final userProfileId = await _getUserProfileId();
      if (userProfileId == null) return;

      final rows = await supabase
          .from('favoritos')
          .select('evento_id, asistira')
          .eq('usuario_id', userProfileId);

      final favs = Set<String>.from(favoriteIdsNotifier.value);
      final atts = Set<String>.from(attendingIdsNotifier.value);

      for (final r in rows) {
        final evId = r['evento_id'].toString();
        favs.add(evId);
        if (r['asistira'] == true) {
          atts.add(evId);
        }
      }

      favoriteIdsNotifier.value = favs;
      attendingIdsNotifier.value = atts;
      await _saveToLocalStorage();
    } catch (_) {}
  }

  /// Alterna favorito de manera instantánea reactiva + persistencia dual
  Future<bool> toggleFavorite(EventModel event) async {
    final current = Set<String>.from(favoriteIdsNotifier.value);
    final isNowFav = !current.contains(event.id);

    if (isNowFav) {
      current.add(event.id);
      _eventsCache[event.id] = event;
    } else {
      current.remove(event.id);
    }

    // 1. Notificación inmediata a toda la UI (reactivo en 0 ms)
    favoriteIdsNotifier.value = current;

    // 2. Persistir inmediatamente en almacenamiento local del dispositivo
    await _saveToLocalStorage();

    // 3. Persistir en Supabase en segundo plano
    _syncFavoriteWithSupabase(event.id, isNowFav);

    return isNowFav;
  }

  void _syncFavoriteWithSupabase(String eventId, bool isFav) async {
    try {
      final userProfileId = await _getUserProfileId();
      if (userProfileId == null) return;

      final evNum = int.tryParse(eventId) ?? eventId;
      if (isFav) {
        await supabase.from('favoritos').upsert({
          'usuario_id': userProfileId,
          'evento_id': evNum,
          'asistira': isAttending(eventId),
          'notificaciones_activas': true,
        }, onConflict: 'usuario_id,evento_id');
      } else {
        if (!isAttending(eventId)) {
          await supabase
              .from('favoritos')
              .delete()
              .eq('usuario_id', userProfileId)
              .eq('evento_id', evNum);
        }
      }
    } catch (_) {}
  }

  /// Alterna confirmación de asistencia con persistencia dual
  Future<bool> toggleAttendance(EventModel event) async {
    final currentAtt = Set<String>.from(attendingIdsNotifier.value);
    final currentFav = Set<String>.from(favoriteIdsNotifier.value);
    final isNowAttending = !currentAtt.contains(event.id);

    if (isNowAttending) {
      currentAtt.add(event.id);
      currentFav.add(event.id); // Al asistir también es favorito
      _eventsCache[event.id] = event;
    } else {
      currentAtt.remove(event.id);
    }

    // 1. Notificación inmediata a la UI
    attendingIdsNotifier.value = currentAtt;
    favoriteIdsNotifier.value = currentFav;

    // 2. Guardar en disco local
    await _saveToLocalStorage();

    // 3. Guardar en Supabase
    try {
      final userProfileId = await _getUserProfileId();
      if (userProfileId != null) {
        final evNum = int.tryParse(event.id) ?? event.id;
        await supabase.from('favoritos').upsert({
          'usuario_id': userProfileId,
          'evento_id': evNum,
          'asistira': isNowAttending,
          'notificaciones_activas': true,
        }, onConflict: 'usuario_id,evento_id');
      }
    } catch (_) {}

    return isNowAttending;
  }

  /// Guarda eventos en memoria y caché
  void cacheEvents(List<EventModel> events) {
    for (final e in events) {
      _eventsCache[e.id] = e;
    }
    _saveToLocalStorage();
  }

  /// Obtiene los eventos favoritos para la pantalla de Favoritos
  Future<List<EventModel>> fetchFavoriteEvents() async {
    await init();
    final ids = favoriteIdsNotifier.value.toList();
    if (ids.isEmpty) return [];

    try {
      final fetched = await _eventService.fetchEventsByIds(ids);
      for (final e in fetched) {
        _eventsCache[e.id] = e;
      }
      await _saveToLocalStorage();
    } catch (_) {}

    final result = <EventModel>[];
    for (final id in ids) {
      final cached = _eventsCache[id];
      if (cached != null) {
        result.add(cached.copyWith(
          isFavorite: true,
          isAttending: isAttending(id),
        ));
      }
    }

    return result;
  }

  /// Obtiene los eventos a los que el usuario confirmó asistencia
  Future<List<EventModel>> fetchAttendingEvents() async {
    await init();
    final ids = attendingIdsNotifier.value.toList();
    if (ids.isEmpty) return [];

    try {
      final fetched = await _eventService.fetchEventsByIds(ids);
      for (final e in fetched) {
        _eventsCache[e.id] = e;
      }
      await _saveToLocalStorage();
    } catch (_) {}

    final result = <EventModel>[];
    for (final id in ids) {
      final cached = _eventsCache[id];
      if (cached != null) {
        result.add(cached.copyWith(
          isFavorite: isFavorite(id),
          isAttending: true,
        ));
      }
    }

    return result;
  }

  /// Limpia la sesión local al cerrar sesión
  void clear() {
    _cachedUserProfileId = null;
    _initialized = false;
    favoriteIdsNotifier.value = {};
    attendingIdsNotifier.value = {};
    _eventsCache.clear();
  }
}
