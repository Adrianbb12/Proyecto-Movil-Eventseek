import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../models/event.dart';
import '../supabase_client.dart';
import '../utils/event_category_helper.dart';

class EventService {
  /// Obtiene la lista completa de categorías.
  /// Si alguna de las categorías estándar no existe en la base de datos,
  /// intenta sincronizarla automáticamente con Supabase.
  Future<List<Map<String, dynamic>>> fetchCategories() async {
    List<Map<String, dynamic>> dbCategories = [];
    try {
      final rows = await supabase
          .from('categorias')
          .select('id,nombre')
          .order('nombre');
      dbCategories = List<Map<String, dynamic>>.from(rows);
    } catch (_) {}

    // Conjunto de nombres existentes en minúsculas
    final existingNames = dbCategories
        .map((c) => c['nombre']?.toString().toLowerCase().trim())
        .whereType<String>()
        .toSet();

    // Sincronizar categorías estándar faltantes
    int syntheticId = -100;
    for (final stdCat in AppCategories.list) {
      if (!existingNames.contains(stdCat.toLowerCase().trim())) {
        try {
          final inserted = await supabase
              .from('categorias')
              .insert({'nombre': stdCat})
              .select('id,nombre')
              .single();
          dbCategories.add(inserted);
          existingNames.add(stdCat.toLowerCase().trim());
        } catch (_) {
          // Si no se puede insertar por RLS o falta de permisos en cliente,
          // se asigna un identificador único sintético para que cada chip sea independiente
          dbCategories.add({'id': syntheticId--, 'nombre': stdCat});
        }
      }
    }

    // Ordenar de forma canónica coincidiendo con AppCategories.list
    dbCategories.sort((a, b) {
      final nameA = a['nombre']?.toString() ?? '';
      final nameB = b['nombre']?.toString() ?? '';
      final idxA = AppCategories.list.indexOf(nameA);
      final idxB = AppCategories.list.indexOf(nameB);
      if (idxA != -1 && idxB != -1) return idxA.compareTo(idxB);
      if (idxA != -1) return -1;
      if (idxB != -1) return 1;
      return nameA.compareTo(nameB);
    });

    return dbCategories;
  }

  /// Publica un evento a nombre del usuario actual.
  Future<void> createEvent({
    required String name,
    required String description,
    required String address,
    required int categoryId,
    required LatLng position,
    required DateTime start,
    required DateTime end,
    required double price,
    String? categoryName,
  }) async {
    final profile = await supabase
        .from('usuarios')
        .select('id')
        .eq('auth_user_id', supabase.auth.currentUser!.id)
        .single();

    int finalCategoryId = categoryId;
    if (categoryName != null) {
      try {
        final row = await supabase
            .from('categorias')
            .select('id')
            .ilike('nombre', categoryName.trim())
            .maybeSingle();
        if (row != null && row['id'] != null) {
          finalCategoryId = (row['id'] as num).toInt();
        } else {
          try {
            final created = await supabase
                .from('categorias')
                .insert({'nombre': categoryName.trim()})
                .select('id')
                .single();
            finalCategoryId = (created['id'] as num).toInt();
          } catch (_) {}
        }
      } catch (_) {}
    }

    // Si aún es sintético o inválido, enlazar con un id de categoría real existente
    if (finalCategoryId <= 0) {
      try {
        final firstCat = await supabase
            .from('categorias')
            .select('id')
            .limit(1)
            .maybeSingle();
        if (firstCat != null && firstCat['id'] != null) {
          finalCategoryId = (firstCat['id'] as num).toInt();
        } else {
          finalCategoryId = 1;
        }
      } catch (_) {
        finalCategoryId = 1;
      }
    }

    await supabase.from('eventos').insert({
      'creador_id': profile['id'],
      'categoria_id': finalCategoryId,
      'nombre': name.trim(),
      'descripcion': description.trim(),
      'direccion': address.trim(),
      'latitud': position.latitude,
      'longitud': position.longitude,
      'inicio': start.toUtc().toIso8601String(),
      'termino': end.toUtc().toIso8601String(),
      'costo': price,
      'estado': 'publicado',
    });
  }

  EventModel mapRow(Map<String, dynamic> row) {
    final rawCategory = row['categorias'];
    final category = rawCategory is Map<String, dynamic>
        ? rawCategory['nombre']?.toString()
        : rawCategory is List && rawCategory.isNotEmpty
            ? (rawCategory.first as Map)['nombre']?.toString()
            : null;

    final rawFeatured = row['eventos_destacados'];
    final isFeatured = rawFeatured is List
        ? rawFeatured.isNotEmpty
        : rawFeatured is Map && rawFeatured.isNotEmpty;

    final cost = (row['costo'] as num?)?.toDouble() ?? 0.0;
    final currency = row['moneda']?.toString() ?? 'MXN';

    DateTime? start;
    if (row['inicio'] != null) {
      start = DateTime.tryParse(row['inicio'].toString())?.toLocal();
    }
    start ??= DateTime.now();

    DateTime? end;
    if (row['termino'] != null) {
      end = DateTime.tryParse(row['termino'].toString())?.toLocal();
    }

    final dateLabel =
        '${start.day.toString().padLeft(2, '0')}/'
        '${start.month.toString().padLeft(2, '0')}/${start.year} · '
        '${start.hour.toString().padLeft(2, '0')}:'
        '${start.minute.toString().padLeft(2, '0')}';

    final lat = (row['latitud'] as num?)?.toDouble() ?? 19.4326;
    final lng = (row['longitud'] as num?)?.toDouble() ?? -99.1332;

    return EventModel(
      id: row['id'].toString(),
      name: row['nombre']?.toString() ?? 'Sin título',
      description: row['descripcion']?.toString() ?? '',
      place: row['direccion']?.toString() ?? 'Ubicación no especificada',
      dateLabel: dateLabel,
      priceLabel: cost == 0
          ? 'Gratis'
          : '${cost.toStringAsFixed(cost % 1 == 0 ? 0 : 2)} $currency',
      price: cost,
      category: category ?? 'Otros',
      position: LatLng(lat, lng),
      trending: isFeatured,
      startDate: start,
      endDate: end,
      status: row['estado']?.toString() ?? 'publicado',
      capacity: (row['capacidad'] as num?)?.toInt(),
      creatorId: row['creador_id']?.toString(),
    );
  }

  Future<List<EventModel>> fetchUpcomingEvents() async {
    final rows = await supabase
        .from('eventos')
        .select(
          'id,creador_id,nombre,descripcion,direccion,latitud,longitud,inicio,termino,'
          'costo,moneda,estado,capacidad,categorias(nombre),eventos_destacados(evento_id)',
        )
        .eq('estado', 'publicado')
        .gte('termino', DateTime.now().toUtc().toIso8601String())
        .order('inicio');

    return rows.map((row) => mapRow(row)).toList();
  }

  Future<EventModel?> fetchEventById(String id) async {
    try {
      final row = await supabase
          .from('eventos')
          .select(
            'id,creador_id,nombre,descripcion,direccion,latitud,longitud,inicio,termino,'
            'costo,moneda,estado,capacidad,categorias(nombre),eventos_destacados(evento_id)',
          )
          .eq('id', id)
          .maybeSingle();

      if (row == null) return null;
      return mapRow(row);
    } catch (_) {
      return null;
    }
  }

  Future<List<EventModel>> fetchEventsByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    try {
      final rows = await supabase
          .from('eventos')
          .select(
            'id,creador_id,nombre,descripcion,direccion,latitud,longitud,inicio,termino,'
            'costo,moneda,estado,capacidad,categorias(nombre),eventos_destacados(evento_id)',
          )
          .inFilter('id', ids);

      return rows.map((row) => mapRow(row)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Obtiene los eventos creados por el usuario actual
  Future<List<EventModel>> fetchMyEvents() async {
    final user = supabase.auth.currentUser;
    if (user == null) return [];

    try {
      final profile = await supabase
          .from('usuarios')
          .select('id')
          .eq('auth_user_id', user.id)
          .maybeSingle();

      if (profile == null) return [];
      final profileId = profile['id'];

      final rows = await supabase
          .from('eventos')
          .select(
            'id,creador_id,nombre,descripcion,direccion,latitud,longitud,inicio,termino,'
            'costo,moneda,estado,capacidad,categorias(nombre),eventos_destacados(evento_id)',
          )
          .eq('creador_id', profileId)
          .order('inicio', ascending: false);

      return rows.map((row) => mapRow(row)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Actualiza los detalles de un evento (descripción, nombre, dirección, precio, horario, estado)
  Future<void> updateEventDetails({
    required String eventId,
    String? name,
    String? description,
    String? address,
    double? price,
    DateTime? start,
    DateTime? end,
    String? status,
  }) async {
    final updates = <String, dynamic>{};
    if (name != null) updates['nombre'] = name.trim();
    if (description != null) updates['descripcion'] = description.trim();
    if (address != null) updates['direccion'] = address.trim();
    if (price != null) updates['costo'] = price;
    if (start != null) updates['inicio'] = start.toUtc().toIso8601String();
    if (end != null) updates['termino'] = end.toUtc().toIso8601String();
    if (status != null) updates['estado'] = status.trim().toLowerCase();

    if (updates.isEmpty) return;

    await supabase.from('eventos').update(updates).eq('id', eventId);
  }

  /// Elimina permanentemente un evento de la base de datos
  Future<void> deleteEvent(String eventId) async {
    final evNum = int.tryParse(eventId) ?? eventId;
    await supabase.from('eventos').delete().eq('id', evNum);
  }

  /// Obtiene la lista de personas que confirmaron asistencia al evento
  Future<List<Map<String, dynamic>>> fetchEventAttendees(String eventId) async {
    try {
      final evNum = int.tryParse(eventId) ?? eventId;
      try {
        final rows = await supabase
            .from('favoritos')
            .select('created_at, asistira, usuarios(id, nombre, email, ciudad)')
            .eq('evento_id', evNum)
            .eq('asistira', true)
            .order('created_at', ascending: false);

        final attendees = <Map<String, dynamic>>[];
        for (final r in rows) {
          final rawUser = r['usuarios'];
          Map<String, dynamic>? user;
          if (rawUser is Map<String, dynamic>) {
            user = rawUser;
          } else if (rawUser is List && rawUser.isNotEmpty && rawUser.first is Map) {
            user = rawUser.first as Map<String, dynamic>;
          }

          if (user != null) {
            attendees.add({
              'id': user['id']?.toString() ?? '',
              'name': user['nombre']?.toString() ?? 'Usuario',
              'email': user['email']?.toString() ?? '',
              'city': user['ciudad']?.toString() ?? '',
              'confirmedAt': r['created_at'] != null
                  ? DateTime.tryParse(r['created_at'].toString())?.toLocal()
                  : null,
            });
          }
        }
        if (attendees.isNotEmpty || rows.isNotEmpty) {
          return attendees;
        }
      } catch (innerError) {
        debugPrint('Aviso: Intento de join directo en favoritos falló ($innerError). Probando fallback.');
      }

      // Fallback en 2 pasos si el join no está disponible en la vista de Supabase
      final favRows = await supabase
          .from('favoritos')
          .select('usuario_id, created_at')
          .eq('evento_id', evNum)
          .eq('asistira', true);

      if (favRows.isEmpty) return [];

      final userIds = favRows
          .map((r) => r['usuario_id'])
          .where((id) => id != null)
          .toList();

      if (userIds.isEmpty) return [];

      final userRows = await supabase
          .from('usuarios')
          .select('id, nombre, email, ciudad')
          .inFilter('id', userIds);

      final userMap = {for (final u in userRows) u['id']?.toString(): u};

      final result = <Map<String, dynamic>>[];
      for (final r in favRows) {
        final uid = r['usuario_id']?.toString();
        final u = userMap[uid];
        if (u != null) {
          result.add({
            'id': u['id']?.toString() ?? '',
            'name': u['nombre']?.toString() ?? 'Usuario',
            'email': u['email']?.toString() ?? '',
            'city': u['ciudad']?.toString() ?? '',
            'confirmedAt': r['created_at'] != null
                ? DateTime.tryParse(r['created_at'].toString())?.toLocal()
                : null,
          });
        }
      }
      return result;
    } catch (e) {
      debugPrint('Error al obtener lista de asistentes: $e');
      return [];
    }
  }
}
