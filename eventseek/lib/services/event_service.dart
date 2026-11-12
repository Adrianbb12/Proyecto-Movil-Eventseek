import 'package:latlong2/latlong.dart';

import '../models/event.dart';
import '../supabase_client.dart';

class EventService {
  Future<List<Map<String, dynamic>>> fetchCategories() {
    return supabase.from('categorias').select('id,nombre').order('nombre');
  }

  /// Publica un evento a nombre del usuario actual (estado y moneda usan
  /// los valores por defecto de la tabla: 'publicado' y 'MXN').
  Future<void> createEvent({
    required String name,
    required String description,
    required String address,
    required int categoryId,
    required LatLng position,
    required DateTime start,
    required DateTime end,
    required double price,
  }) async {
    final profile = await supabase
        .from('usuarios')
        .select('id')
        .eq('auth_user_id', supabase.auth.currentUser!.id)
        .single();

    await supabase.from('eventos').insert({
      'creador_id': profile['id'],
      'categoria_id': categoryId,
      'nombre': name.trim(),
      'descripcion': description.trim(),
      'direccion': address.trim(),
      'latitud': position.latitude,
      'longitud': position.longitude,
      'inicio': start.toUtc().toIso8601String(),
      'termino': end.toUtc().toIso8601String(),
      'costo': price,
    });
  }

  Future<List<EventModel>> fetchUpcomingEvents() async {
    final rows = await supabase
        .from('eventos')
        .select(
          'id,nombre,descripcion,direccion,latitud,longitud,inicio,termino,'
          'costo,moneda,categorias(nombre),eventos_destacados(evento_id)',
        )
        .eq('estado', 'publicado')
        .gte('termino', DateTime.now().toUtc().toIso8601String())
        .order('inicio');

    return rows.map((row) {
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
      final cost = (row['costo'] as num).toDouble();
      final currency = row['moneda']?.toString() ?? 'MXN';
      final start = DateTime.parse(row['inicio'].toString()).toLocal();
      final dateLabel =
          '${start.day.toString().padLeft(2, '0')}/'
          '${start.month.toString().padLeft(2, '0')}/${start.year} · '
          '${start.hour.toString().padLeft(2, '0')}:'
          '${start.minute.toString().padLeft(2, '0')}';

      return EventModel(
        id: row['id'].toString(),
        name: row['nombre'].toString(),
        description: row['descripcion'].toString(),
        place: row['direccion'].toString(),
        dateLabel: dateLabel,
        priceLabel: cost == 0 ? 'Gratis' : '${cost.toStringAsFixed(cost % 1 == 0 ? 0 : 2)} $currency',
        price: cost,
        category: category ?? 'Otros',
        position: LatLng(
          (row['latitud'] as num).toDouble(),
          (row['longitud'] as num).toDouble(),
        ),
        trending: isFeatured,
      );
    }).toList();
  }
}
